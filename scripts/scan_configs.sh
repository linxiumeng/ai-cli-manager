#!/usr/bin/env bash
set -euo pipefail

# Scan and detect existing configurations

scan_codex_configs() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local config_exists=0
  local auth_exists=0

  if [[ -f "$codex_dir/config.toml" ]]; then
    config_exists=1
  fi

  if [[ -f "$codex_dir/auth.json" ]]; then
    auth_exists=1
  fi

  printf '%s|%s|%s\n' "$codex_dir" "$config_exists" "$auth_exists"
}

scan_ccswitch_configs() {
  local ccswitch_dir="${HOME}/.cc-switch"
  local config_dirs=""
  local count=0

  if [[ ! -d "$ccswitch_dir" ]]; then
    printf '0\n'
    return
  fi

  config_dirs=$(find "$ccswitch_dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null || true)
  count=$(echo "$config_dirs" | grep -c . || echo "0")

  printf '%s\n' "$count"
  if [[ "$count" -gt 0 ]]; then
    echo "$config_dirs"
  fi
}

print_config_scan_results() {
  local codex_info=""
  local codex_dir=""
  local config_exists=""
  local auth_exists=""
  local ccswitch_count=""

  codex_info="$(scan_codex_configs)"
  IFS='|' read -r codex_dir config_exists auth_exists <<<"$codex_info"

  ccswitch_count="$(scan_ccswitch_configs | head -1)"

  cat <<EOF

=== Configuration Scan Results ===

Codex Configuration:
  Location: $codex_dir
  config.toml: $(if [[ "$config_exists" == "1" ]]; then echo "✓ exists"; else echo "✗ not found"; fi)
  auth.json: $(if [[ "$auth_exists" == "1" ]]; then echo "✓ exists"; else echo "✗ not found"; fi)

cc-switch Configuration:
  Status: $(if [[ "$ccswitch_count" -gt 0 ]]; then echo "✓ installed ($ccswitch_count configs)"; else echo "✗ not installed"; fi)

EOF
}

get_config_target_options() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local ccswitch_count=""
  local options=""

  ccswitch_count="$(scan_ccswitch_configs | head -1)"

  # Always show Codex option
  options+="1|Codex default config|$codex_dir"$'\n'

  # Show cc-switch option if installed
  if [[ "$ccswitch_count" -gt 0 ]]; then
    options+="2|cc-switch (create new config)|${HOME}/.cc-switch/custom-config"$'\n'
  fi

  # Show custom path option
  options+="3|Custom path (manual input)|custom"$'\n'

  printf '%s' "$options"
}

print_config_target_menu() {
  local options=""
  local option_num=""
  local option_name=""
  local option_path=""

  options="$(get_config_target_options)"

  printf '\nSelect configuration target:\n'
  while IFS='|' read -r option_num option_name option_path; do
    [[ -n "$option_num" ]] || continue
    printf '  %s. %s\n' "$option_num" "$option_name"
    if [[ "$option_path" != "custom" ]]; then
      printf '     Path: %s\n' "$option_path"
    fi
  done <<<"$options"
  printf '  0. Cancel\n'
}

select_config_target() {
  local selection=""
  local options=""
  local selected_path=""
  local custom_path=""

  print_config_scan_results
  print_config_target_menu

  printf '\nYour choice: '
  read -r selection || true

  options="$(get_config_target_options)"

  case "$selection" in
    0)
      echo "" >&2
      echo "Configuration cancelled" >&2
      return 1
      ;;
    1|2)
      selected_path=$(echo "$options" | grep "^${selection}|" | cut -d'|' -f3)
      if [[ -n "$selected_path" ]]; then
        printf '%s\n' "$selected_path"
        return 0
      else
        echo "Invalid selection" >&2
        return 1
      fi
      ;;
    3)
      printf 'Enter custom config path: '
      read -r custom_path || true
      if [[ -z "$custom_path" ]]; then
        echo "No path provided" >&2
        return 1
      fi
      # Expand path
      custom_path=$(eval echo "$custom_path")
      printf '%s\n' "$custom_path"
      return 0
      ;;
    *)
      echo "Invalid selection: $selection" >&2
      return 1
      ;;
  esac
}
