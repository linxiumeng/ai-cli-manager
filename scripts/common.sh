#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_ROOT="${HOME}/.codex-configurator"
STATE_FILE="$STATE_ROOT/state.json"
CURRENT_LANGUAGE=""

clear_translation_variables() {
  local variable_name=""

  while IFS= read -r variable_name; do
    unset "$variable_name"
  done < <(compgen -A variable MSG_ || true)
}

ensure_state_root() {
  mkdir -p "$STATE_ROOT"
}

detect_default_language() {
  local locale_value="${LC_ALL:-${LANG:-en_US}}"

  if [[ "$locale_value" == zh* || "$locale_value" == *"CN"* ]]; then
    printf '%s\n' "zh_CN"
  else
    printf '%s\n' "en_US"
  fi
}

set_language() {
  local requested="${1:-}"
  local resolved="en_US"
  local lang_file=""

  case "$requested" in
    zh_CN|en_US)
      resolved="$requested"
      ;;
  esac

  lang_file="$PROJECT_ROOT/scripts/i18n/${resolved}.sh"

  clear_translation_variables
  CURRENT_LANGUAGE="$resolved"

  # shellcheck disable=SC1090
  source "$lang_file"
}
