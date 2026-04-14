#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_ROOT="${HOME}/.codex-configurator"
STATE_FILE="$STATE_ROOT/state.json"
CURRENT_LANGUAGE=""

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
  local lang_file="$PROJECT_ROOT/scripts/i18n/${requested}.sh"

  if [[ ! -f "$lang_file" ]]; then
    lang_file="$PROJECT_ROOT/scripts/i18n/en_US.sh"
  fi

  CURRENT_LANGUAGE="$(basename "$lang_file" .sh)"

  # shellcheck disable=SC1090
  source "$lang_file"
}
