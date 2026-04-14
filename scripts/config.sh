#!/usr/bin/env bash
set -euo pipefail

render_config_toml() {
  local existing="${1:-}"
  local model="$2"
  local endpoint="$3"
  local filtered=""

  filtered="$(
    printf '%s' "$existing" | awk '
      BEGIN { in_table = 0 }
      /^[[:space:]]*\[/ {
        in_table = 1
        print
        next
      }
      !in_table && /^[[:space:]]*(model|endpoint)[[:space:]]*=/ {
        next
      }
      { print }
    '
  )"

  printf 'model = "%s"\nendpoint = "%s"\n' "$model" "$endpoint"
  if [[ -n "$filtered" ]]; then
    printf '%s\n' "$filtered"
  fi
}

render_auth_json() {
  local existing="${1-}"
  local api_key="$2"

  if [[ -z "$existing" ]]; then
    existing='{}'
  fi

  AUTH_JSON_EXISTING="$existing" AUTH_JSON_API_KEY="$api_key" python3 - <<'PY'
import json
import os
import sys

raw_existing = os.environ["AUTH_JSON_EXISTING"]
api_key = os.environ["AUTH_JSON_API_KEY"]

try:
    loaded = json.loads(raw_existing)
except Exception:
    print("Invalid auth JSON input", file=sys.stderr)
    sys.exit(1)

if not isinstance(loaded, dict):
    print("Auth JSON must be an object", file=sys.stderr)
    sys.exit(1)

loaded["apiKey"] = api_key
if "token" in loaded:
    loaded["token"] = api_key

print(json.dumps(loaded, separators=(",", ":")))
PY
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
