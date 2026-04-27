#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

load_endpoint_catalog() {
  local json_file="$1"

  python3 - "$json_file" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    data = json.load(handle)

for item in sorted(
    data,
    key=lambda item: (
        0 if item.get("isDefault") else 1,
        str(item.get("id", "")),
    ),
):
    is_default = 1 if item.get("isDefault") else 0
    print(
        f'{item["id"]}|{item["displayName"]}|{item["baseURL"]}|{item["healthcheckPath"]}|{is_default}'
    )
PY
}

test_endpoint() {
  local name="$1"
  local base_url="$2"
  local path="$3"
  local auth_header="${4:-}"
  local priority_score="${5:-0}"
  local connect_timeout="${NODE_PROVIDER_CONNECT_TIMEOUT:-3}"
  local max_time="${NODE_PROVIDER_MAX_TIME:-8}"
  local url="${base_url%/}/${path#/}"
  local curl_args=(
    -sS
    --connect-timeout "$connect_timeout"
    --max-time "$max_time"
    -o /dev/null
    -w '%{http_code} %{time_total}'
  )
  local http_code="000"
  local time_total="999.999"
  local ok_flag="0"
  local latency_ms="999999"
  local result=""

  [[ -n "$auth_header" ]] && curl_args+=(-H "Authorization: Bearer $auth_header")

  if result="$(curl "${curl_args[@]}" "$url" 2>/dev/null)"; then
    read -r http_code time_total <<<"$result"
  fi

  if [[ "$http_code" =~ ^[23][0-9][0-9]$ || "$http_code" == "401" ]]; then
    ok_flag="1"
  fi

  latency_ms="$(python3 - "$time_total" <<'PY'
import sys

try:
    value = float(sys.argv[1])
except Exception:
    value = 999.999

print(int(round(value * 1000)))
PY
)"

  printf '%s|%s|%s|%s|%s\n' "$name" "$base_url" "$ok_flag" "$priority_score" "$latency_ms"
}

sort_endpoint_results() {
  sort -t'|' -k3,3nr -k4,4nr -k5,5n -k1,1
}

probe_endpoint_with_backoff() {
  local name="$1"
  local base_url="$2"
  local path="$3"
  local auth_header="${4:-}"
  local priority_score="${5:-0}"
  local -a attempt_timeouts=()
  local total_attempts=0
  local retry_sequence=""
  local attempt=0
  local current_timeout=""
  local result=""
  local timeout_value=""

  while IFS= read -r timeout_value; do
    [[ -n "$timeout_value" ]] || continue
    attempt_timeouts+=("$timeout_value")
  done < <(get_retry_timeout_values)
  total_attempts="${#attempt_timeouts[@]}"
  retry_sequence="$(format_retry_timeout_sequence "/")"

  for current_timeout in "${attempt_timeouts[@]}"; do
    attempt=$((attempt + 1))

    # Show spinner during test
    printf '\r⠋ 正在测试 %s...' "$name"

    NODE_PROVIDER_CONNECT_TIMEOUT="$current_timeout" NODE_PROVIDER_MAX_TIME="$current_timeout" result="$(test_endpoint "$name" "$base_url" "$path" "$auth_header" "$priority_score")"

    printf '\r\033[K'

    if [[ "$(printf '%s' "$result" | cut -d'|' -f3)" == "1" ]]; then
      printf '%s\n' "$result"
      return 0
    fi

    if (( attempt < total_attempts )); then
      printf 'Endpoint "%s" did not respond within %ss during connectivity check. Retrying (%s/%s)...\n' "$name" "$current_timeout" "$((attempt + 1))" "$total_attempts" >&2
    fi
  done

  printf 'Endpoint connection failed for "%s": tried %s and got stuck at the endpoint connectivity check stage.\n' "$name" "$retry_sequence" >&2
  printf '%s\n' "$result"
  return 1
}
