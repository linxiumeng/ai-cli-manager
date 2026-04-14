#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/ui.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/detect.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/backup.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/config.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/node_provider.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_node.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_codex.sh"

choose_model() {
  local selection=""

  read -r -p 'Model (default: gpt-5.4): ' selection || true
  selection="${selection:-gpt-5.4}"
  printf '%s\n' "$selection"
}

load_first_endpoint_row() {
  local catalog_file="$PROJECT_ROOT/scripts/data/built_in_nodes.json"
  local first_row=""

  if [[ ! -f "$catalog_file" ]]; then
    echo "Endpoint catalog missing: $catalog_file" >&2
    return 1
  fi

  first_row="$(load_endpoint_catalog "$catalog_file" | head -n 1 || true)"
  if [[ -z "$first_row" ]]; then
    echo "No endpoints available in catalog: $catalog_file" >&2
    return 1
  fi

  printf '%s\n' "$first_row"
}

load_first_endpoint() {
  local first_row=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""

  first_row="$(load_first_endpoint_row)"
  IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_healthcheck endpoint_default <<<"$first_row"
  printf '%s\n' "$endpoint_url"
}

run_endpoint_flow() {
  local catalog_file="$PROJECT_ROOT/scripts/data/built_in_nodes.json"
  local collected=""
  local line=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""
  local priority_score=""
  local sorted=""
  local best_line=""
  local best_name=""
  local best_url=""
  local best_ok=""
  local best_priority=""
  local best_latency=""

  if [[ ! -f "$catalog_file" ]]; then
    echo "Endpoint catalog missing: $catalog_file" >&2
    return 1
  fi

  while IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_healthcheck endpoint_default; do
    [[ -n "$endpoint_id" ]] || continue
    priority_score="$endpoint_default"
    line="$(test_endpoint "$endpoint_name" "$endpoint_url" "$endpoint_healthcheck" "" "$priority_score")"
    collected+="$line"$'\n'
  done < <(load_endpoint_catalog "$catalog_file")

  sorted="$(printf '%s' "$collected" | sed '/^[[:space:]]*$/d' | sort_endpoint_results || true)"
  if [[ -z "$sorted" ]]; then
    echo "No endpoint results."
    return 1
  fi

  printf 'Endpoint test results:\n'
  while IFS='|' read -r best_name best_url best_ok best_priority best_latency; do
    [[ -n "$best_name" ]] || continue
    if [[ "$best_ok" == "1" ]]; then
      printf '  [OK] %s (%s) %sms\n' "$best_name" "$best_url" "$best_latency"
    else
      printf '  [FAIL] %s (%s)\n' "$best_name" "$best_url"
    fi
  done <<<"$sorted"

  best_line="$(printf '%s\n' "$sorted" | head -n 1)"
  IFS='|' read -r best_name best_url best_ok best_priority best_latency <<<"$best_line"
  printf 'Recommended endpoint: %s\n' "$best_url"
}

restore_backup_flow() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local backups=""
  local backup_entry=""
  local selected_index=""
  local selected_backup=""
  local txn_dir=""
  local config_path="$codex_dir/config.toml"
  local auth_path="$codex_dir/auth.json"
  local restored_any=0
  local had_config=0
  local had_auth=0
  local i=0
  local -a backup_entries=()

  backups="$(list_backups)"
  if [[ -z "$backups" ]]; then
    printf 'No backups found.\n'
    return 1
  fi

  printf 'Available backups:\n'
  while IFS= read -r backup_entry; do
    [[ -n "$backup_entry" ]] || continue
    backup_entries+=("$backup_entry")
    i=$((i + 1))
    printf '  %s) %s\n' "$i" "$backup_entry"
  done <<<"$backups"

  printf 'Select backup number to restore: '
  read -r selected_index || true
  if ! [[ "$selected_index" =~ ^[0-9]+$ ]] || (( selected_index < 1 || selected_index > ${#backup_entries[@]} )); then
    printf 'Invalid backup selection.\n'
    return 1
  fi

  selected_backup="${backup_entries[$((selected_index - 1))]}"
  if [[ ! -d "$selected_backup" ]]; then
    printf 'Selected backup directory is missing: %s\n' "$selected_backup"
    return 1
  fi

  mkdir -p "$codex_dir"
  txn_dir="$(mktemp -d "${TMPDIR:-/tmp}/codex-restore.XXXXXX")"

  if [[ -f "$config_path" ]]; then
    cp "$config_path" "$txn_dir/config.toml.bak"
    had_config=1
  fi

  if [[ -f "$auth_path" ]]; then
    cp "$auth_path" "$txn_dir/auth.json.bak"
    had_auth=1
  fi

  if [[ -f "$selected_backup/config.toml" ]]; then
    if ! cp "$selected_backup/config.toml" "$config_path"; then
      printf 'Failed to restore config.toml from backup.\n' >&2
      if (( had_config == 1 )); then
        cp "$txn_dir/config.toml.bak" "$config_path"
      else
        rm -f "$config_path"
      fi
      if (( had_auth == 1 )); then
        cp "$txn_dir/auth.json.bak" "$auth_path"
      else
        rm -f "$auth_path"
      fi
      rm -rf "$txn_dir"
      return 1
    fi
    restored_any=1
  fi

  if [[ -f "$selected_backup/auth.json" ]]; then
    if ! cp "$selected_backup/auth.json" "$auth_path"; then
      printf 'Failed to restore auth.json from backup.\n' >&2
      if (( had_config == 1 )); then
        cp "$txn_dir/config.toml.bak" "$config_path"
      else
        rm -f "$config_path"
      fi
      if (( had_auth == 1 )); then
        cp "$txn_dir/auth.json.bak" "$auth_path"
      else
        rm -f "$auth_path"
      fi
      rm -rf "$txn_dir"
      return 1
    fi
    restored_any=1
  fi

  rm -rf "$txn_dir"

  if (( restored_any == 0 )); then
    printf 'Selected backup contains no restorable files.\n'
    return 1
  fi

  printf 'Restore completed from %s\n' "$selected_backup"
}

configure_flow() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local existing_config=""
  local existing_auth=""
  local endpoint_row=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_healthcheck=""
  local endpoint_default=""
  local endpoint_test_result=""
  local endpoint_result_name=""
  local endpoint_result_url=""
  local endpoint_result_ok=""
  local endpoint_result_priority=""
  local endpoint_result_latency=""
  local selected_model=""
  local selected_endpoint=""
  local api_key=""
  local rendered_config=""
  local rendered_auth=""
  local backup_dir=""
  local confirmation=""

  selected_model="$(choose_model)"
  endpoint_row="$(load_first_endpoint_row)"
  IFS='|' read -r endpoint_id endpoint_name selected_endpoint endpoint_healthcheck endpoint_default <<<"$endpoint_row"

  endpoint_test_result="$(test_endpoint "$endpoint_name" "$selected_endpoint" "$endpoint_healthcheck" "" "$endpoint_default")"
  IFS='|' read -r endpoint_result_name endpoint_result_url endpoint_result_ok endpoint_result_priority endpoint_result_latency <<<"$endpoint_test_result"
  if [[ "$endpoint_result_ok" == "1" ]]; then
    printf 'Endpoint check: [OK] %s (%s) %sms\n' "$endpoint_result_name" "$endpoint_result_url" "$endpoint_result_latency"
  else
    printf 'Endpoint check: [FAIL] %s (%s)\n' "$endpoint_result_name" "$endpoint_result_url"
  fi

  printf 'API key (leave blank to keep current): '
  read -r api_key || true

  if [[ -f "$codex_dir/config.toml" ]]; then
    existing_config="$(cat "$codex_dir/config.toml")"
  fi

  if [[ -f "$codex_dir/auth.json" ]]; then
    existing_auth="$(cat "$codex_dir/auth.json")"
  else
    existing_auth='{}'
  fi

  rendered_config="$(render_config_toml "$existing_config" "$selected_model" "$selected_endpoint")"

  if [[ -n "$api_key" ]]; then
    rendered_auth="$(render_auth_json "$existing_auth" "$api_key")"
  else
    rendered_auth="$existing_auth"
  fi

  printf 'Configuration preview (config.toml):\n'
  printf '%s\n' "$rendered_config"
  printf 'Configuration preview (auth.json):\n'
  printf '%s\n' "$rendered_auth"
  printf 'Apply these changes? [y/N]: '
  read -r confirmation || true
  case "$confirmation" in
    y|Y|yes|YES)
      ;;
    *)
      printf 'Configuration update cancelled.\n'
      return 0
      ;;
  esac

  backup_dir="$(create_backup "$codex_dir" "before-configure-flow")"
  if ! write_config_files "$codex_dir" "$rendered_config" "$rendered_auth"; then
    printf 'Failed to update configuration files.\n' >&2
    return 1
  fi

  printf 'Configuration updated in %s\n' "$codex_dir"
  printf 'Backup created at %s\n' "$backup_dir"
}

main() {
  local selection=""
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local backup_dir=""
  local new_language=""

  init_language

  while true; do
    printf '%s\n' "$(msg WELCOME)"
    print_main_menu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r selection; then
      printf '\n'
      break
    fi

    case "$selection" in
      1)
        ensure_codex_installed
        printf 'Codex installation check completed.\n'
        ;;
      2)
        configure_flow
        ;;
      3)
        run_endpoint_flow
        ;;
      4)
        backup_dir="$(create_backup "$codex_dir" "manual-menu-backup")"
        printf 'Backup created at %s\n' "$backup_dir"
        ;;
      5)
        restore_backup_flow
        ;;
      6)
        if [[ "$CURRENT_LANGUAGE" == "zh_CN" ]]; then
          new_language="en_US"
        else
          new_language="zh_CN"
        fi
        set_language "$new_language"
        save_language_preference
        printf 'Language switched to %s\n' "$CURRENT_LANGUAGE"
        ;;
      7)
        collect_environment_summary
        ;;
      8)
        printf '%s\n' "$(msg MENU_EXIT)"
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$selection"
        ;;
    esac

    printf '\n'
  done
}

main "$@"
