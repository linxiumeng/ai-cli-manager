#!/usr/bin/env bash
set -euo pipefail

# Source bash utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/bash_utils.sh"

render_config_toml() {
  local existing="${1:-}"
  local model="$2"
  local endpoint="$3"

  # If no existing config, create minimal one
  if [[ -z "$existing" ]]; then
    cat <<EOF
model = "$model"
endpoint = "$endpoint"
EOF
    return
  fi

  # First pass: detect stale yunyi provider (localhost)
  local has_stale_yunyi=0
  local in_yunyi_section=0
  while IFS= read -r line; do
    local trimmed="${line#"${line%%[![:space:]]*}"}"

    if [[ "$trimmed" =~ ^\[model_providers\.yunyi\]$ ]]; then
      in_yunyi_section=1
      continue
    fi

    if [[ "$trimmed" =~ ^\[.*\]$ ]]; then
      in_yunyi_section=0
      continue
    fi

    if (( in_yunyi_section == 1 )); then
      if [[ "$line" =~ base_url.*127\.0\.0\.1:15721 ]] || [[ "$line" =~ base_url.*localhost:15721 ]]; then
        has_stale_yunyi=1
        break
      fi
    fi
  done <<< "$existing"

  # Second pass: render output
  local -a output_lines=()
  local current_section=""
  local skip_section=0
  local saw_table=0
  local remove_top_model_provider=0

  if (( has_stale_yunyi == 1 )); then
    remove_top_model_provider=1
  fi

  # Add model and endpoint at the top
  output_lines+=("model = \"$model\"")
  output_lines+=("endpoint = \"$endpoint\"")

  while IFS= read -r line; do
    local trimmed="${line#"${line%%[![:space:]]*}"}"

    # Check for section headers
    if [[ "$trimmed" =~ ^\[.*\]$ ]]; then
      saw_table=1

      # Check if this is the stale yunyi provider
      if (( has_stale_yunyi == 1 )) && [[ "$trimmed" =~ ^\[model_providers\.yunyi\]$ ]]; then
        skip_section=1
        continue
      else
        skip_section=0
      fi

      current_section="$trimmed"
      output_lines+=("$line")
      continue
    fi

    # Skip lines in stale provider section
    if (( skip_section == 1 )); then
      continue
    fi

    # Skip top-level model/endpoint lines (we already added them)
    if (( saw_table == 0 )); then
      if [[ "$trimmed" =~ ^model[[:space:]]*= ]] || [[ "$trimmed" =~ ^endpoint[[:space:]]*= ]]; then
        continue
      fi
      # Skip stale model_provider = "yunyi" line
      if (( remove_top_model_provider == 1 )) && [[ "$trimmed" =~ ^model_provider[[:space:]]*=[[:space:]]*\"yunyi\" ]]; then
        continue
      fi
    fi

    output_lines+=("$line")
  done <<< "$existing"

  # Remove trailing empty lines
  while (( ${#output_lines[@]} > 0 )); do
    local last_idx=$((${#output_lines[@]} - 1))
    if [[ -z "${output_lines[$last_idx]}" ]]; then
      unset 'output_lines[$last_idx]'
    else
      break
    fi
  done

  # Print output
  if (( ${#output_lines[@]} > 0 )); then
    printf '%s\n' "${output_lines[@]}"
  fi
}

render_auth_json() {
  local existing="${1-}"
  local api_key="$2"

  if [[ -z "$existing" ]]; then
    existing='{}'
  fi

  # Validate JSON (basic check)
  if ! echo "$existing" | grep -q '^{.*}$'; then
    echo "Invalid auth JSON input" >&2
    return 1
  fi

  # Parse existing JSON
  local auth_mode=""
  local openai_key=""

  auth_mode="$(json_get "$existing" "auth_mode")"
  openai_key="$(json_get "$existing" "OPENAI_API_KEY")"

  # Update apiKey
  existing="$(json_set "$existing" "apiKey" "$api_key")"

  # Check for stale configurations and update
  if [[ "$auth_mode" == "chatgpt" ]] || [[ "$openai_key" == "PROXY_MANAGED" ]]; then
    existing="$(json_set "$existing" "auth_mode" "apikey")"
    existing="$(json_set "$existing" "token" "$api_key")"
    # Remove stale keys
    existing="$(json_remove "$existing" "OPENAI_API_KEY")"
    existing="$(json_remove "$existing" "tokens")"
    existing="$(json_remove "$existing" "last_refresh")"
  fi

  echo "$existing"
}

write_config_files() {
  local codex_dir="$1"
  local config_contents="$2"
  local auth_contents="$3"
  local config_path="$codex_dir/config.toml"
  local auth_path="$codex_dir/auth.json"
  local txn_dir=""
  local had_config=0
  local had_auth=0

  rollback_from_snapshot() {
    if [[ "$had_config" -eq 1 ]]; then
      cp "$txn_dir/config.toml.bak" "$config_path"
    else
      rm -f "$config_path"
    fi

    if [[ "$had_auth" -eq 1 ]]; then
      cp "$txn_dir/auth.json.bak" "$auth_path"
    else
      rm -f "$auth_path"
    fi
  }

  mkdir -p "$codex_dir"

  if [[ -d "$config_path" || -d "$auth_path" ]]; then
    return 1
  fi

  txn_dir="$(mktemp -d "${TMPDIR:-/tmp}/codex-config-write.XXXXXX")"

  if [[ -f "$config_path" ]]; then
    cp "$config_path" "$txn_dir/config.toml.bak"
    had_config=1
  fi

  if [[ -f "$auth_path" ]]; then
    cp "$auth_path" "$txn_dir/auth.json.bak"
    had_auth=1
  fi

  printf '%s\n' "$config_contents" > "$txn_dir/config.toml.new"
  printf '%s\n' "$auth_contents" > "$txn_dir/auth.json.new"

  if ! cp "$txn_dir/config.toml.new" "$config_path"; then
    rollback_from_snapshot
    rm -rf "$txn_dir"
    return 1
  fi

  if ! cp "$txn_dir/auth.json.new" "$auth_path"; then
    rollback_from_snapshot
    rm -rf "$txn_dir"
    return 1
  fi

  rm -rf "$txn_dir"
}
