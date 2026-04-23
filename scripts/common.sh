#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_ROOT="${HOME}/.codex-configurator"
STATE_FILE="$STATE_ROOT/state.json"
CURRENT_LANGUAGE=""

get_retry_timeout_values() {
  if declare -p RETRY_TIMEOUTS >/dev/null 2>&1; then
    printf '%s\n' "${RETRY_TIMEOUTS[@]}"
  else
    printf '%s\n' 10 20 30
  fi
}

format_retry_timeout_sequence() {
  local separator="${1:-/}"
  local value=""
  local joined=""
  local first=1

  while IFS= read -r value; do
    [[ -n "$value" ]] || continue
    if (( first == 1 )); then
      joined="${value}s"
      first=0
    else
      joined="${joined}${separator}${value}s"
    fi
  done < <(get_retry_timeout_values)

  printf '%s\n' "$joined"
}

retry_with_backoff() {
  local stage_label="$1"
  shift
  local -a attempt_timeouts=()
  local attempt=0
  local total_attempts=0
  local current_timeout=""
  local timeout_value=""

  while IFS= read -r timeout_value; do
    [[ -n "$timeout_value" ]] || continue
    attempt_timeouts+=("$timeout_value")
  done < <(get_retry_timeout_values)
  total_attempts="${#attempt_timeouts[@]}"

  for current_timeout in "${attempt_timeouts[@]}"; do
    attempt=$((attempt + 1))
    export RETRY_TIMEOUT_SECONDS="$current_timeout"
    if "$@"; then
      unset RETRY_TIMEOUT_SECONDS
      return 0
    fi

    if (( attempt < total_attempts )); then
      printf 'Stage "%s" did not complete in %ss. Retrying (%s/%s)...\n' "$stage_label" "$current_timeout" "$((attempt + 1))" "$total_attempts" >&2
    fi
  done

  unset RETRY_TIMEOUT_SECONDS
  return 1
}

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

save_language_preference() {
  local language_to_save="$CURRENT_LANGUAGE"

  if [[ -z "$language_to_save" ]]; then
    language_to_save="$(detect_default_language)"
  fi

  ensure_state_root
  python3 - "$STATE_FILE" "$language_to_save" <<'PY'
import json
import os
import sys

state_file = sys.argv[1]
language = sys.argv[2]
state = {}

if os.path.exists(state_file):
    try:
        with open(state_file, "r", encoding="utf-8") as handle:
            loaded = json.load(handle)
        if isinstance(loaded, dict):
            state = loaded
    except Exception:
        state = {}

state["language"] = language

with open(state_file, "w", encoding="utf-8") as handle:
    json.dump(state, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
PY
}

load_saved_language() {
  local saved=""

  if [[ -f "$STATE_FILE" ]]; then
    saved="$(python3 - "$STATE_FILE" <<'PY'
import json
import sys

state_file = sys.argv[1]

try:
    with open(state_file, "r", encoding="utf-8") as handle:
        loaded = json.load(handle)
except Exception:
    sys.exit(0)

if isinstance(loaded, dict):
    language = loaded.get("language")
    if isinstance(language, str):
        print(language)
PY
)"
    case "$saved" in
      en_US|zh_CN)
        printf '%s\n' "$saved"
        ;;
    esac
  fi
}

init_language() {
  local saved=""

  saved="$(load_saved_language || true)"

  if [[ -n "$saved" ]]; then
    set_language "$saved"
  else
    set_language "$(detect_default_language)"
  fi
}
