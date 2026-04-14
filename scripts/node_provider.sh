#!/usr/bin/env bash
set -euo pipefail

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

  if [[ "$http_code" =~ ^[23][0-9][0-9]$ ]]; then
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
