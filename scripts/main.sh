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

  printf 'Model (default: gpt-5.4): '
  read -r selection || true
  selection="${selection:-gpt-5.4}"
  printf '%s\n' "$selection"
}

load_first_endpoint() {
  local catalog_file="$PROJECT_ROOT/scripts/data/built_in_nodes.json"
  local first_row=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""

  if [[ ! -f "$catalog_file" ]]; then
    echo "Endpoint catalog missing: $catalog_file" >&2
    return 1
  fi

  first_row="$(load_endpoint_catalog "$catalog_file" | head -n 1 || true)"
  if [[ -z "$first_row" ]]; then
    echo "No endpoints available in catalog: $catalog_file" >&2
    return 1
  fi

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

configure_flow() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local existing_config=""
  local existing_auth=""
  local selected_model=""
  local selected_endpoint=""
  local api_key=""
  local rendered_config=""
  local rendered_auth=""
  local backup_dir=""

  selected_model="$(choose_model)"
  selected_endpoint="$(load_first_endpoint)"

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

  backup_dir="$(create_backup "$codex_dir" "before-configure-flow")"
  write_config_files "$codex_dir" "$rendered_config" "$rendered_auth"

  printf 'Configuration updated in %s\n' "$codex_dir"
  printf 'Backup created at %s\n' "$backup_dir"
}

main() {
  local selection=""
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local backup_dir=""
  local backups=""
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
        backups="$(list_backups)"
        if [[ -z "$backups" ]]; then
          printf 'No backups found.\n'
        else
          printf '%s\n' "$backups"
        fi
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
