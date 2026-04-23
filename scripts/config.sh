#!/usr/bin/env bash
set -euo pipefail

render_config_toml() {
  local existing="${1:-}"
  local model="$2"
  local endpoint="$3"
  CONFIG_TOML_EXISTING="$existing" CONFIG_TOML_MODEL="$model" CONFIG_TOML_ENDPOINT="$endpoint" python3 - <<'PY'
import os
import re

existing = os.environ["CONFIG_TOML_EXISTING"]
model = os.environ["CONFIG_TOML_MODEL"]
endpoint = os.environ["CONFIG_TOML_ENDPOINT"]
lines = existing.splitlines()

provider_base_urls = {}
current_provider = None
top_model_provider = None
saw_table = False

for line in lines:
    stripped = line.strip()

    provider_match = re.match(r"^\[model_providers\.([^\]]+)\]\s*$", stripped)
    if provider_match:
        current_provider = provider_match.group(1)
        saw_table = True
        continue

    if stripped.startswith("["):
        current_provider = None
        saw_table = True
        continue

    if not saw_table:
        top_model_match = re.match(r'^model_provider\s*=\s*"([^"]+)"\s*$', stripped)
        if top_model_match:
            top_model_provider = top_model_match.group(1)

    if current_provider:
        base_url_match = re.match(r'^\s*base_url\s*=\s*"([^"]+)"\s*$', line)
        if base_url_match:
            provider_base_urls[current_provider] = base_url_match.group(1)

stale_provider_names = set()
if provider_base_urls.get("yunyi") in {
    "http://127.0.0.1:15721/v1",
    "http://localhost:15721/v1",
}:
    stale_provider_names.add("yunyi")

rendered_lines = [f'model = "{model}"', f'endpoint = "{endpoint}"']
current_provider = None
skip_provider_block = False
saw_table = False
remove_top_model_provider = top_model_provider in stale_provider_names

for line in lines:
    stripped = line.strip()

    provider_match = re.match(r"^\[model_providers\.([^\]]+)\]\s*$", stripped)
    if provider_match:
        current_provider = provider_match.group(1)
        skip_provider_block = current_provider in stale_provider_names
        saw_table = True
        if skip_provider_block:
            continue
        rendered_lines.append(line)
        continue

    if stripped.startswith("["):
        current_provider = None
        skip_provider_block = False
        saw_table = True
        rendered_lines.append(line)
        continue

    if skip_provider_block:
        continue

    if not saw_table:
        if re.match(r"^\s*(model|endpoint)\s*=", line):
            continue
        if remove_top_model_provider and re.match(r"^\s*model_provider\s*=", line):
            continue

    rendered_lines.append(line)

while rendered_lines and rendered_lines[-1] == "":
    rendered_lines.pop()

print("\n".join(rendered_lines))
PY
}

render_auth_json() {
  local existing="${1-}"
  local api_key="$2"

  if [[ -z "$existing" ]]; then
    existing='{}'
  fi

  AUTH_JSON_EXISTING="$existing" AUTH_JSON_API_KEY="$api_key" python3 - <<'PY'
import json
import os
import sys

raw_existing = os.environ["AUTH_JSON_EXISTING"]
api_key = os.environ["AUTH_JSON_API_KEY"]

try:
    loaded = json.loads(raw_existing)
except Exception:
    print("Invalid auth JSON input", file=sys.stderr)
    sys.exit(1)

if not isinstance(loaded, dict):
    print("Auth JSON must be an object", file=sys.stderr)
    sys.exit(1)

loaded["apiKey"] = api_key

is_stale_chatgpt_session = loaded.get("auth_mode") == "chatgpt"
is_stale_proxy_managed = loaded.get("OPENAI_API_KEY") == "PROXY_MANAGED"

if is_stale_chatgpt_session or is_stale_proxy_managed:
    loaded["auth_mode"] = "apikey"
    if "token" in loaded:
        loaded["token"] = api_key

    for stale_key in ("OPENAI_API_KEY", "tokens", "last_refresh"):
        loaded.pop(stale_key, None)

print(json.dumps(loaded, separators=(",", ":")))
PY
}

write_config_files() {
  local codex_dir="$1"
  local config_contents="$2"
  local auth_contents="$3"
  local config_path="$codex_dir/config.toml"
  local auth_path="$codex_dir/auth.json"
  local txn_dir=""
  local had_config=0
  local had_auth=0

  rollback_from_snapshot() {
    if [[ "$had_config" -eq 1 ]]; then
      cp "$txn_dir/config.toml.bak" "$config_path"
    else
      rm -f "$config_path"
    fi

    if [[ "$had_auth" -eq 1 ]]; then
      cp "$txn_dir/auth.json.bak" "$auth_path"
    else
      rm -f "$auth_path"
    fi
  }

  mkdir -p "$codex_dir"

  if [[ -d "$config_path" || -d "$auth_path" ]]; then
    return 1
  fi

  txn_dir="$(mktemp -d "${TMPDIR:-/tmp}/codex-config-write.XXXXXX")"

  if [[ -f "$config_path" ]]; then
    cp "$config_path" "$txn_dir/config.toml.bak"
    had_config=1
  fi

  if [[ -f "$auth_path" ]]; then
    cp "$auth_path" "$txn_dir/auth.json.bak"
    had_auth=1
  fi

  printf '%s\n' "$config_contents" > "$txn_dir/config.toml.new"
  printf '%s\n' "$auth_contents" > "$txn_dir/auth.json.new"

  if ! cp "$txn_dir/config.toml.new" "$config_path"; then
    rollback_from_snapshot
    rm -rf "$txn_dir"
    return 1
  fi

  if ! cp "$txn_dir/auth.json.new" "$auth_path"; then
    rollback_from_snapshot
    rm -rf "$txn_dir"
    return 1
  fi

  rm -rf "$txn_dir"
}
