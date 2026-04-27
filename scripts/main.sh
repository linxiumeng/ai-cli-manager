#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_ENDPOINT_BEST_URL=""
RUN_ENDPOINT_SORTED_RESULTS=""
QUICK_START_CANCELLED_FOR_CCSWITCH=0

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
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_claude.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_gemini.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/uninstall_codex.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/uninstall_claude.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/uninstall_gemini.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/update_codex.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/update_claude.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/update_gemini.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/reset_config.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/check_download_sources.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/scan_configs.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/bash_utils.sh"

choose_model() {
  local selection=""

  read -r -p 'Model (default: gpt-5.4): ' selection || true
  selection="${selection:-gpt-5.4}"
  printf '%s\n' "$selection"
}

resolve_target_config_dir() {
  local raw_path="${1:-}"

  if [[ -z "$raw_path" ]]; then
    echo ""
    return
  fi

  # Use bash_utils expand_path function
  expand_path "$raw_path"
}

ccswitch_installed() {
  [[ -d "${HOME}/.cc-switch" ]]
}

urlencode_value() {
  local raw_value="${1-}"
  urlencode "$raw_value"
}

base64_encode_value() {
  local raw_value="${1-}"
  base64_encode "$raw_value"
}

normalize_ccswitch_app() {
  local raw_app="${1:-codex}"
  local normalized=""

  normalized="$(normalize_lowercase "$raw_app")"

  if [[ "$normalized" == "claude" ]]; then
    echo "claude"
  else
    echo "codex"
  fi
}

normalize_ccswitch_endpoint() {
  local endpoint="$1"
  local app="${2:-codex}"
  local scheme=""
  local netloc=""
  local path=""

  # Parse URL components
  scheme="${endpoint%%://*}"
  netloc="${endpoint#*://}"
  netloc="${netloc%%/*}"
  path="${endpoint#*://${netloc}}"

  # Remove trailing slash from path
  path="${path%/}"

  # Add /v1 for codex if not present
  if [[ "$app" == "codex" ]] && [[ "$path" != */v1 ]]; then
    if [[ -z "$path" || "$path" == "/" ]]; then
      path="/v1"
    else
      path="${path}/v1"
    fi
  fi

  # Reconstruct URL
  echo "${scheme}://${netloc}${path}"
}

build_ccswitch_provider_name() {
  local endpoint="$1"
  local app="${2:-codex}"
  local host=""
  local label=""

  # Extract hostname from URL
  host="${endpoint#*://}"
  host="${host%%/*}"

  # Set label based on app
  if [[ "$app" == "claude" ]]; then
    label="Claude 配置助手"
  else
    label="Codex 配置助手"
  fi

  # Build provider name
  if [[ -n "$host" ]]; then
    echo "${label} - ${host}"
  else
    echo "$label"
  fi
}

build_ccswitch_import_url() {
  local model="$1"
  local endpoint="$2"
  local api_key="$3"
  local app="${4:-codex}"
  local normalized_app=""
  local normalized_endpoint=""
  local provider_name=""
  local homepage="https://dev.leapmotor.work/codex-configurator"

  normalized_app="$(normalize_ccswitch_app "$app")"
  normalized_endpoint="$(normalize_ccswitch_endpoint "$endpoint" "$normalized_app")"
  provider_name="$(build_ccswitch_provider_name "$normalized_endpoint" "$normalized_app")"

  printf 'ccswitch://v1/import?resource=provider&app=%s&name=%s&homepage=%s&endpoint=%s&apiKey=%s&enabled=true\n' \
    "$(urlencode_value "$normalized_app")" \
    "$(urlencode_value "$provider_name")" \
    "$(urlencode_value "$homepage")" \
    "$(urlencode_value "$normalized_endpoint")" \
    "$(urlencode_value "$api_key")"
}

launch_external_url() {
  local target_url="$1"

  if command -v open >/dev/null 2>&1; then
    open "$target_url" >/dev/null 2>&1
    return $?
  fi

  if command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$target_url" >/dev/null 2>&1
    return $?
  fi

  if command -v powershell.exe >/dev/null 2>&1; then
    powershell.exe -NoProfile -Command "Start-Process '$target_url'" >/dev/null 2>&1
    return $?
  fi

  return 1
}

offer_ccswitch_import() {
  local model="$1"
  local endpoint="$2"
  local api_key="${3-}"
  local confirmation=""
  local import_url=""

  if ! ccswitch_installed; then
    return 0
  fi

  if [[ -z "$api_key" ]]; then
    printf '%s\n' "$(msg CCSWITCH_IMPORT_APIKEY_MISSING)"
    return 0
  fi

  printf '%s ' "$(msg CCSWITCH_IMPORT_PROMPT)"
  read -r confirmation || true
  case "$confirmation" in
    y|Y|yes|YES)
      ;;
    *)
      printf '%s\n' "$(msg CCSWITCH_IMPORT_SKIPPED)"
      return 0
      ;;
  esac

  import_url="$(build_ccswitch_import_url "$model" "$endpoint" "$api_key")"
  if launch_external_url "$import_url"; then
    printf '%s\n' "$(msg CCSWITCH_IMPORT_STARTED)"
  else
    printf '%s\n' "$(msg CCSWITCH_IMPORT_FAILED)" >&2
    return 1
  fi
}

get_endpoint_catalog_file() {
  printf '%s\n' "${CODEX_CONFIG_ENDPOINT_CATALOG:-$PROJECT_ROOT/scripts/data/built_in_nodes.json}"
}

load_first_endpoint_row() {
  local catalog_file=""
  local first_row=""

  catalog_file="$(get_endpoint_catalog_file)"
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

collect_sorted_endpoint_results() {
  local catalog_file=""
  local collected=""
  local line=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""
  local priority_score=""
  local sorted=""

  catalog_file="$(get_endpoint_catalog_file)"
  if [[ ! -f "$catalog_file" ]]; then
    echo "Endpoint catalog missing: $catalog_file" >&2
    return 1
  fi

  while IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_healthcheck endpoint_default; do
    [[ -n "$endpoint_id" ]] || continue
    priority_score="$endpoint_default"
    line="$(probe_endpoint_with_backoff "$endpoint_name" "$endpoint_url" "$endpoint_healthcheck" "" "$priority_score" || true)"
    collected+="$line"$'\n'
  done < <(load_endpoint_catalog "$catalog_file")

  sorted="$(printf '%s' "$collected" | sed '/^[[:space:]]*$/d' | sort_endpoint_results || true)"
  if [[ -z "$sorted" ]]; then
    echo "No endpoint results." >&2
    return 1
  fi

  printf '%s\n' "$sorted"
}

print_endpoint_results() {
  local sorted_results="${1:-}"
  local retry_sequence=""
  local best_line=""
  local best_name=""
  local best_url=""
  local best_ok=""
  local best_priority=""
  local best_latency=""

  printf 'Endpoint test results:\n'
  while IFS='|' read -r best_name best_url best_ok best_priority best_latency; do
    [[ -n "$best_name" ]] || continue
    if [[ "$best_ok" == "1" ]]; then
      printf '  [OK] %s (%s) %sms\n' "$best_name" "$best_url" "$best_latency"
    else
      retry_sequence="$(format_retry_timeout_sequence "/")"
      printf '  [FAIL] %s (%s) after %s\n' "$best_name" "$best_url" "$retry_sequence"
    fi
  done <<<"$sorted_results"

  best_line="$(printf '%s\n' "$sorted_results" | awk -F'|' '$3 == "1" { print; exit }')"
  if [[ -z "$best_line" ]]; then
    printf 'No recommended endpoint available.\n'
    return 1
  fi
  IFS='|' read -r best_name best_url best_ok best_priority best_latency <<<"$best_line"
  printf 'Recommended endpoint: %s\n' "$best_url"
}

run_endpoint_flow() {
  local sorted=""

  sorted="$(collect_sorted_endpoint_results)"
  print_endpoint_results "$sorted"

  printf '\n\033[90m按回车键返回主菜单...\033[0m'
  read -r
}

lookup_endpoint_catalog_row_by_url() {
  local target_url="$1"
  local catalog_file=""
  local endpoint_row=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""

  catalog_file="$(get_endpoint_catalog_file)"
  while IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_healthcheck endpoint_default; do
    [[ -n "$endpoint_id" ]] || continue
    if [[ "$endpoint_url" == "$target_url" ]]; then
      printf '%s|%s|%s|%s|%s\n' "$endpoint_id" "$endpoint_name" "$endpoint_url" "$endpoint_healthcheck" "$endpoint_default"
      return 0
    fi
  done < <(load_endpoint_catalog "$catalog_file")

  return 1
}

select_working_endpoint_from_results() {
  local sorted_results="${1:-}"
  local candidate_name=""
  local candidate_url=""
  local candidate_ok=""
  local candidate_priority=""
  local candidate_latency=""
  local catalog_row=""
  local endpoint_id=""
  local endpoint_name=""
  local endpoint_url=""
  local endpoint_healthcheck=""
  local endpoint_default=""
  local recheck_result=""

  while IFS='|' read -r candidate_name candidate_url candidate_ok candidate_priority candidate_latency; do
    [[ -n "$candidate_name" ]] || continue
    [[ "$candidate_ok" == "1" ]] || continue

    if ! catalog_row="$(lookup_endpoint_catalog_row_by_url "$candidate_url")"; then
      continue
    fi
    IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_healthcheck endpoint_default <<<"$catalog_row"
    recheck_result="$(probe_endpoint_with_backoff "$endpoint_name" "$endpoint_url" "$endpoint_healthcheck" "" "$endpoint_default" || true)"

    if [[ "$(printf '%s' "$recheck_result" | cut -d'|' -f3)" == "1" ]]; then
      printf '%s\n' "$candidate_url"
      return 0
    fi

    printf 'Endpoint connection failed: tried %s and got stuck at the endpoint connectivity check stage. Will try the next speed-tested endpoint.\n' "$(format_retry_timeout_sequence "/")" >&2
  done <<<"$sorted_results"

  printf 'All endpoints are unreachable. Please check your network, proxy, or endpoint address.\n' >&2
  return 1
}

run_endpoint_flow_capture_best() {
  local sorted=""
  local download_sources=""

  RUN_ENDPOINT_BEST_URL=""
  RUN_ENDPOINT_SORTED_RESULTS=""
  sorted="$(collect_sorted_endpoint_results)"
  RUN_ENDPOINT_SORTED_RESULTS="$sorted"
  print_endpoint_results "$sorted"

  # Check CLI download sources
  download_sources="$(check_all_cli_download_sources)"
  print_download_source_results "$download_sources"

  RUN_ENDPOINT_BEST_URL="$(select_working_endpoint_from_results "$sorted")"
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
    printf '  %s) %s [%s]\n' "$i" "$backup_entry" "$(format_backup_timestamp "$backup_entry")"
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
  local selected_endpoint=""
  local api_key=""
  local rendered_config=""
  local rendered_auth=""
  local backup_dir=""
  local confirmation=""
  local selected_model="gpt-5.4"
  if ! run_endpoint_flow_capture_best; then
    return 1
  fi
  selected_endpoint="$RUN_ENDPOINT_BEST_URL"

  printf '%s ' "$(msg API_KEY_PROMPT)"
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
  printf '%s\n' "$(msg RESTART_NOTICE)"
}

manual_configure_flow() {
  local target_dir=""
  local existing_config=""
  local existing_auth="{}"
  local selected_endpoint=""
  local api_key=""
  local rendered_config=""
  local rendered_auth=""
  local backup_dir=""
  local confirmation=""
  local selected_model="gpt-5.4"

  # Use new config scanner to select target
  target_dir="$(select_config_target)"
  if [[ -z "$target_dir" ]]; then
    printf '%s\n' "$(msg MANUAL_TARGET_EMPTY)"
    return 1
  fi

  printf '\nSelected target: %s\n' "$target_dir"

  if ! run_endpoint_flow_capture_best; then
    return 1
  fi
  selected_endpoint="$RUN_ENDPOINT_BEST_URL"

  printf '%s ' "$(msg API_KEY_PROMPT)"
  read -r api_key || true

  if [[ -f "$target_dir/config.toml" ]]; then
    existing_config="$(cat "$target_dir/config.toml")"
  fi

  if [[ -f "$target_dir/auth.json" ]]; then
    existing_auth="$(cat "$target_dir/auth.json")"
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

  backup_dir="$(create_backup "$target_dir" "before-manual-configure")"
  if ! write_config_files "$target_dir" "$rendered_config" "$rendered_auth"; then
    printf 'Failed to update configuration files.\n' >&2
    return 1
  fi

  printf 'Configuration updated in %s\n' "$target_dir"
  printf 'Backup created at %s\n' "$backup_dir"
  printf '%s\n' "$(msg RESTART_NOTICE)"
  offer_ccswitch_import "$selected_model" "$selected_endpoint" "$api_key"
}

quick_start_flow() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local api_key=""
  local confirmation=""
  local existing_config=""
  local existing_auth="{}"
  local selected_model="gpt-5.4"
  local selected_endpoint=""
  local rendered_config=""
  local rendered_auth=""
  local backup_dir=""
  QUICK_START_CANCELLED_FOR_CCSWITCH=0
  collect_environment_summary

  if ccswitch_installed; then
    printf '%s\n' "$(msg CCSWITCH_DETECTED)"
    printf '%s\n' "$(msg CCSWITCH_QUICK_SCOPE)"
    printf '%s\n' "$(msg CCSWITCH_QUICK_HINT)"
    printf '%s ' "$(msg CCSWITCH_QUICK_CONFIRM)"
    read -r confirmation || true
    case "$confirmation" in
      y|Y|yes|YES)
        ;;
      *)
        QUICK_START_CANCELLED_FOR_CCSWITCH=1
        printf 'Quick start cancelled.\n'
        return 0
        ;;
    esac
  fi

  ensure_codex_installed
  printf 'Codex installation check completed.\n'

  if ! run_endpoint_flow_capture_best; then
    return 1
  fi
  selected_endpoint="$RUN_ENDPOINT_BEST_URL"

  backup_dir="$(create_backup "$codex_dir" "quick-start-before-configure")"
  printf 'Backup created at %s\n' "$backup_dir"

  if [[ -f "$codex_dir/config.toml" ]]; then
    existing_config="$(cat "$codex_dir/config.toml")"
  fi

  if [[ -f "$codex_dir/auth.json" ]]; then
    existing_auth="$(cat "$codex_dir/auth.json")"
  fi

  printf '%s ' "$(msg API_KEY_PROMPT)"
  read -r api_key || true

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

  if ! write_config_files "$codex_dir" "$rendered_config" "$rendered_auth"; then
    printf 'Failed to update configuration files.\n' >&2
    return 1
  fi

  printf 'Configuration updated in %s\n' "$codex_dir"
  printf '%s\n' "$(msg RESTART_NOTICE)"
  offer_ccswitch_import "$selected_model" "$selected_endpoint" "$api_key"

  # Offer RTK installation after successful Codex setup
  if [[ -f "$SCRIPT_DIR/install_rtk.sh" ]]; then
    # shellcheck disable=SC1091
    source "$SCRIPT_DIR/install_rtk.sh"
    install_rtk_flow || true
  fi

  printf '%s\n' "$(msg MENU_EXIT)"
}

install_cli_submenu() {
  local install_selection=""

  while true; do
    print_install_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r install_selection; then
      printf '\n'
      break
    fi

    case "$install_selection" in
      1)
        ensure_codex_installed
        printf 'Codex CLI installation check completed.\n'
        ;;
      2)
        ensure_claude_installed
        printf 'Claude CLI installation check completed.\n'
        ;;
      3)
        ensure_gemini_installed
        printf 'Gemini CLI installation check completed.\n'
        ;;
      4)
        printf 'Installing all CLI tools...\n'
        ensure_codex_installed && printf 'Codex CLI: OK\n'
        ensure_claude_installed && printf 'Claude CLI: OK\n'
        ensure_gemini_installed && printf 'Gemini CLI: OK\n'
        printf 'All CLI tools installation completed.\n'
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$install_selection"
        ;;
    esac

    printf '\n'
  done
}

confirm_uninstall() {
  local tool_name="$1"
  local confirm_msg=""
  local reply=""

  confirm_msg="$(printf "$(msg UNINSTALL_CONFIRM)" "$tool_name")"
  printf '%s ' "$confirm_msg"

  if ! read -r reply; then
    printf '\n'
    return 1
  fi

  if [[ "$reply" =~ ^[Yy]$ ]]; then
    return 0
  else
    return 1
  fi
}

uninstall_cli_submenu() {
  local uninstall_selection=""

  while true; do
    print_uninstall_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r uninstall_selection; then
      printf '\n'
      break
    fi

    case "$uninstall_selection" in
      1)
        if confirm_uninstall "Codex CLI"; then
          if uninstall_codex; then
            printf "$(msg UNINSTALL_SUCCESS)\n" "Codex CLI"
          else
            printf "$(msg UNINSTALL_FAILED)\n" "Codex CLI"
          fi
        else
          printf '%s\n' "$(msg UNINSTALL_CANCELLED)"
        fi
        ;;
      2)
        if confirm_uninstall "Claude CLI"; then
          if uninstall_claude; then
            printf "$(msg UNINSTALL_SUCCESS)\n" "Claude CLI"
          else
            printf "$(msg UNINSTALL_FAILED)\n" "Claude CLI"
          fi
        else
          printf '%s\n' "$(msg UNINSTALL_CANCELLED)"
        fi
        ;;
      3)
        if confirm_uninstall "Gemini CLI"; then
          if uninstall_gemini; then
            printf "$(msg UNINSTALL_SUCCESS)\n" "Gemini CLI"
          else
            printf "$(msg UNINSTALL_FAILED)\n" "Gemini CLI"
          fi
        else
          printf '%s\n' "$(msg UNINSTALL_CANCELLED)"
        fi
        ;;
      4)
        if confirm_uninstall "ALL CLI tools"; then
          printf 'Uninstalling all CLI tools...\n'
          uninstall_codex && printf "$(msg UNINSTALL_SUCCESS)\n" "Codex CLI" || printf "$(msg UNINSTALL_FAILED)\n" "Codex CLI"
          uninstall_claude && printf "$(msg UNINSTALL_SUCCESS)\n" "Claude CLI" || printf "$(msg UNINSTALL_FAILED)\n" "Claude CLI"
          uninstall_gemini && printf "$(msg UNINSTALL_SUCCESS)\n" "Gemini CLI" || printf "$(msg UNINSTALL_FAILED)\n" "Gemini CLI"
          printf 'Uninstallation process completed.\n'
        else
          printf '%s\n' "$(msg UNINSTALL_CANCELLED)"
        fi
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$uninstall_selection"
        ;;
    esac

    printf '\n'
  done
}

update_cli_submenu() {
  local update_selection=""

  while true; do
    print_update_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r update_selection; then
      printf '\n'
      break
    fi

    case "$update_selection" in
      1)
        if update_codex; then
          printf "$(msg UPDATE_SUCCESS)\n" "Codex CLI"
        else
          printf "$(msg UPDATE_FAILED)\n" "Codex CLI"
        fi
        ;;
      2)
        if update_claude; then
          printf "$(msg UPDATE_SUCCESS)\n" "Claude CLI"
        else
          printf "$(msg UPDATE_FAILED)\n" "Claude CLI"
        fi
        ;;
      3)
        if update_gemini; then
          printf "$(msg UPDATE_SUCCESS)\n" "Gemini CLI"
        else
          printf "$(msg UPDATE_FAILED)\n" "Gemini CLI"
        fi
        ;;
      4)
        printf 'Updating all CLI tools...\n'
        update_codex && printf "$(msg UPDATE_SUCCESS)\n" "Codex CLI" || printf "$(msg UPDATE_FAILED)\n" "Codex CLI"
        update_claude && printf "$(msg UPDATE_SUCCESS)\n" "Claude CLI" || printf "$(msg UPDATE_FAILED)\n" "Claude CLI"
        update_gemini && printf "$(msg UPDATE_SUCCESS)\n" "Gemini CLI" || printf "$(msg UPDATE_FAILED)\n" "Gemini CLI"
        printf 'Update process completed.\n'
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$update_selection"
        ;;
    esac

    printf '\n'
  done
}

reset_config_submenu() {
  local reset_selection=""

  while true; do
    print_reset_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r reset_selection; then
      printf '\n'
      break
    fi

    case "$reset_selection" in
      1)
        if reset_to_default_config; then
          printf '%s\n' "$(msg RESET_SUCCESS)"
        else
          printf '%s\n' "$(msg RESET_CANCELLED)"
        fi
        ;;
      2)
        if reset_ccswitch_to_default; then
          printf '%s\n' "$(msg RESET_SUCCESS)"
        else
          printf '%s\n' "$(msg RESET_CANCELLED)"
        fi
        ;;
      3)
        printf 'Resetting all configurations...\n'
        reset_to_default_config
        reset_ccswitch_to_default
        printf '%s\n' "$(msg RESET_SUCCESS)"
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$reset_selection"
        ;;
    esac

    printf '\n'
  done
}

cli_management_submenu() {
  local cli_selection=""

  while true; do
    print_cli_management_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r cli_selection; then
      printf '\n'
      break
    fi

    case "$cli_selection" in
      1)
        install_cli_submenu
        ;;
      2)
        update_cli_submenu
        ;;
      3)
        uninstall_cli_submenu
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$cli_selection"
        ;;
    esac

    printf '\n'
  done
}

restore_and_reset_submenu() {
  local restore_selection=""

  while true; do
    print_restore_submenu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r restore_selection; then
      printf '\n'
      break
    fi

    case "$restore_selection" in
      1)
        restore_backup_flow
        ;;
      2)
        reset_config_submenu
        ;;
      0)
        break
        ;;
      *)
        printf 'Invalid selection: %s\n' "$restore_selection"
        ;;
    esac

    printf '\n'
  done
}

main() {
  local selection=""
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local backup_dir=""
  local new_language=""

  init_language

  while true; do
    print_welcome_banner
    printf '%s\n' "$(msg WELCOME)"
    print_main_menu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    if ! read -r selection; then
      printf '\n'
      break
    fi

    case "$selection" in
      1)
        quick_start_flow
        if [[ "$QUICK_START_CANCELLED_FOR_CCSWITCH" != "1" ]]; then
          break
        fi
        ;;
      2)
        collect_environment_summary
        ;;
      3)
        cli_management_submenu
        ;;
      4)
        run_endpoint_flow
        ;;
      5)
        configure_flow
        ;;
      6)
        manual_configure_flow
        ;;
      7)
        backup_dir="$(create_backup "$codex_dir" "manual-menu-backup")"
        printf 'Backup created at %s\n' "$backup_dir"
        ;;
      8)
        restore_and_reset_submenu
        ;;
      9)
        if [[ "$CURRENT_LANGUAGE" == "zh_CN" ]]; then
          new_language="en_US"
        else
          new_language="zh_CN"
        fi
        set_language "$new_language"
        save_language_preference
        printf 'Language switched to %s\n' "$CURRENT_LANGUAGE"
        ;;
      0)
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

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
