#!/usr/bin/env bash
set -euo pipefail

render_config_toml() {
  local existing="${1:-}"
  local model="$2"
  local endpoint="$3"
  local filtered=""

  filtered="$(printf '%s' "$existing" | grep -Ev '^[[:space:]]*(model|endpoint)[[:space:]]*=' || true)"

  printf 'model = "%s"\nendpoint = "%s"\n' "$model" "$endpoint"
  if [[ -n "$filtered" ]]; then
    printf '%s\n' "$filtered"
  fi
}

render_auth_json() {
  local existing="${1:-{}}"
  local api_key="$2"

  if [[ "$existing" == *'"token"'* ]]; then
    printf '{"apiKey":"%s","token":"%s"}\n' "$api_key" "$api_key"
  else
    printf '{"apiKey":"%s"}\n' "$api_key"
  fi
}

write_config_files() {
  local codex_dir="$1"
  local config_contents="$2"
  local auth_contents="$3"

  mkdir -p "$codex_dir"
  printf '%s\n' "$config_contents" > "$codex_dir/config.toml"
  printf '%s\n' "$auth_contents" > "$codex_dir/auth.json"
}
