#!/usr/bin/env bash
set -euo pipefail

# Check CLI download sources connectivity and latency

check_download_source() {
  local name="$1"
  local url="$2"
  local timeout="${3:-5}"
  local start_time=""
  local end_time=""
  local latency=""
  local http_code=""

  start_time=$(date +%s%N 2>/dev/null || date +%s000)
  http_code=$(curl -o /dev/null -s -w "%{http_code}" --max-time "$timeout" -I "$url" 2>/dev/null || echo "000")
  end_time=$(date +%s%N 2>/dev/null || date +%s000)

  # Calculate latency in milliseconds
  if [[ "$start_time" =~ ^[0-9]+$ ]] && [[ "$end_time" =~ ^[0-9]+$ ]]; then
    latency=$(( (end_time - start_time) / 1000000 ))
  else
    latency="unknown"
  fi

  if [[ "$http_code" =~ ^(200|301|302|404)$ ]]; then
    # 200 OK, 301/302 redirect, 404 means server is reachable
    printf '%s|%s|%s|%s\n' "$name" "$url" "OK" "$latency"
  else
    printf '%s|%s|%s|%s\n' "$name" "$url" "FAIL" "timeout"
  fi
}

check_all_cli_download_sources() {
  local results=""

  echo "Checking CLI official download sources..." >&2
  echo "" >&2

  # Codex (npm registry)
  results+="$(check_download_source "Codex (npm official)" "https://registry.npmjs.org/@openai/codex" 5)"$'\n'
  results+="$(check_download_source "Codex (npm mirror CN)" "https://registry.npmmirror.com/@openai/codex" 5)"$'\n'

  # Claude official
  results+="$(check_download_source "Claude (official installer)" "https://claude.ai/install.sh" 5)"$'\n'
  results+="$(check_download_source "Claude (Homebrew)" "https://formulae.brew.sh/cask/claude" 5)"$'\n'

  # Gemini (npm registry)
  results+="$(check_download_source "Gemini (npm official)" "https://registry.npmjs.org/@google/generative-ai-cli" 5)"$'\n'

  printf '%s' "$results"
}

print_download_source_results() {
  local results="$1"
  local name=""
  local url=""
  local status=""
  local latency=""

  printf '\n=== CLI Official Download Sources ===\n'
  while IFS='|' read -r name url status latency; do
    [[ -n "$name" ]] || continue
    if [[ "$status" == "OK" ]]; then
      printf '  [OK] %s - %sms\n' "$name" "$latency"
    else
      printf '  [FAIL] %s - %s\n' "$name" "$latency"
    fi
  done <<<"$results"
  printf '\n'
}
