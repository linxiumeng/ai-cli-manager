#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT

menu_home="$workspace/menu-home"
mkdir -p "$menu_home"
output="$(printf '8\n' | HOME="$menu_home" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$output" "Welcome to Codex Configurator" "main menu should display English welcome text"
assert_contains "$output" "Codex Configurator Setup Wizard" "main menu should display the banner heading"
assert_contains "$output" "1. Quick start (recommended for beginners)" "main menu should place quick start first"
assert_contains "$output" "2. Check environment" "main menu should place environment detection second"
assert_contains "$output" "3. Install Codex (if missing)" "main menu should annotate install behavior"
assert_contains "$output" "4. Configure endpoint and speed test" "main menu should merge configure and test flow"
assert_contains "$output" "5. Manual config target (advanced / cc-switch)" "main menu should expose manual target configuration"
assert_contains "$output" "9. Exit" "main menu should include a stable English exit option"

configure_home="$workspace/configure-home"
configure_codex_home="$configure_home/.codex"
fake_bin="$workspace/fake-bin"
mkdir -p "$configure_home" "$configure_codex_home" "$fake_bin"
cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf '200 0.010'
EOF
chmod +x "$fake_bin/curl"
cat > "$fake_bin/open" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$1" >> "${TEST_OPEN_LOG:?}"
EOF
chmod +x "$fake_bin/open"

configure_output="$(printf '4\nsk-test\ny\n8\n' | HOME="$configure_home" CODEX_HOME="$configure_codex_home" PATH="$fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$configure_output" "Endpoint test results:" "configure flow should run endpoint speed tests before writing"
assert_contains "$configure_output" "Recommended endpoint:" "configure flow should show the recommended endpoint"
assert_contains "$configure_output" "Configuration preview (config.toml):" "configure flow should print a config preview"
assert_contains "$configure_output" "Configuration preview (auth.json):" "configure flow should print an auth preview"
assert_contains "$configure_output" "Apply these changes? [y/N]:" "configure flow should require explicit confirmation"
assert_contains "$configure_output" "Please paste your purchased API key:" "configure flow should show the detailed API key prompt"

configured_toml="$(cat "$configure_codex_home/config.toml")"
assert_contains "$configured_toml" 'model = "gpt-5.4"' "configure flow should retain the default model when no model is explicitly selected"

configured_auth="$(cat "$configure_codex_home/auth.json")"
assert_contains "$configured_auth" '"apiKey":"sk-test"' "configure flow should persist the provided API key"

restore_home="$workspace/restore-home"
restore_codex_home="$restore_home/.codex"
restore_backup_root="$restore_home/.codex-configurator/backups"
restore_backup_dir="$restore_backup_root/20260101T000000Z-ABCDEF"
mkdir -p "$restore_codex_home" "$restore_backup_dir"

printf 'model = "restored-model"\nendpoint = "https://restored.example.invalid"\n' > "$restore_backup_dir/config.toml"
printf '{"apiKey":"restored-key"}\n' > "$restore_backup_dir/auth.json"
printf 'model = "current-model"\nendpoint = "https://current.example.invalid"\n' > "$restore_codex_home/config.toml"
printf '{"apiKey":"current-key"}\n' > "$restore_codex_home/auth.json"

restore_output="$(printf '7\n1\n8\nRESTORE\n9\n' | HOME="$restore_home" CODEX_HOME="$restore_codex_home" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$restore_output" "2026-01-01" "restore menu should display a readable backup date for each entry"
assert_contains "$restore_output" "Restore completed from" "restore menu flow should restore from a selected backup"
assert_eq 'model = "restored-model"
endpoint = "https://restored.example.invalid"' "$(cat "$restore_codex_home/config.toml")" "restore flow should replace config.toml with backed-up content"
assert_eq '{"apiKey":"restored-key"}' "$(cat "$restore_codex_home/auth.json")" "restore flow should replace auth.json with backed-up content"

quick_home="$workspace/quick-home"
quick_codex_home="$quick_home/.codex"
quick_state_root="$quick_home/.codex-configurator"
mkdir -p "$quick_home" "$quick_codex_home" "$quick_state_root"
printf 'model = "old-model"\nendpoint = "https://old.example.invalid"\n' > "$quick_codex_home/config.toml"
printf '{"apiKey":"old-key"}\n' > "$quick_codex_home/auth.json"

quick_output="$(printf '1\nnew-quick-key\ny\n' | HOME="$quick_home" CODEX_HOME="$quick_codex_home" PATH="$fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$quick_output" "os=" "quick start should check the environment first"
assert_contains "$quick_output" "Endpoint test results:" "quick start should run endpoint tests"
assert_contains "$quick_output" "Backup created at" "quick start should create a backup before writing"
assert_contains "$quick_output" "Please restart Codex" "quick start should remind the user to restart Codex"
assert_contains "$quick_output" "Exit" "quick start should exit when finished"

quick_auth="$(cat "$quick_codex_home/auth.json")"
assert_contains "$quick_auth" '"apiKey":"new-quick-key"' "quick start should persist the provided API key"

ccswitch_quick_home="$workspace/ccswitch-quick-home"
ccswitch_quick_codex_home="$ccswitch_quick_home/.codex"
ccswitch_manual_target="$ccswitch_quick_home/.cc-switch/custom-codex-profile"
mkdir -p "$ccswitch_quick_home/.cc-switch" "$ccswitch_quick_codex_home"
printf 'model = "existing-model"\nendpoint = "https://existing.example.invalid"\n' > "$ccswitch_quick_codex_home/config.toml"
printf '{"apiKey":"existing-key"}\n' > "$ccswitch_quick_codex_home/auth.json"

ccswitch_quick_output="$(printf '1\nn\n5\n%s\nmanual-key\ny\n9\n' "$ccswitch_manual_target" | HOME="$ccswitch_quick_home" CODEX_HOME="$ccswitch_quick_codex_home" PATH="$fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$ccswitch_quick_output" "cc-switch detected" "quick start should warn when cc-switch is present"
assert_contains "$ccswitch_quick_output" "Quick start will only modify your local Codex config" "quick start should explain the local-only write scope"
assert_contains "$ccswitch_quick_output" "Manual config target" "quick start should point experienced users to manual configuration"
assert_contains "$ccswitch_quick_output" "Configuration updated in $ccswitch_manual_target" "manual target flow should write to the user-selected directory after declining quick start"
assert_eq 'model = "existing-model"
endpoint = "https://existing.example.invalid"' "$(cat "$ccswitch_quick_codex_home/config.toml")" "declining quick start because of cc-switch should leave the local Codex config unchanged"
assert_contains "$(cat "$ccswitch_manual_target/config.toml")" 'endpoint = "https://dev.leapmotor.work/ai_api/v1"' "manual target flow should create the selected endpoint in the custom target directory"
assert_contains "$(cat "$ccswitch_manual_target/auth.json")" '"apiKey":"manual-key"' "manual target flow should write auth.json into the custom target directory"

ccswitch_import_home="$workspace/ccswitch-import-home"
ccswitch_import_codex_home="$ccswitch_import_home/.codex"
ccswitch_import_open_log="$workspace/ccswitch-import-open.log"
mkdir -p "$ccswitch_import_home/.cc-switch" "$ccswitch_import_codex_home"
: > "$ccswitch_import_open_log"
ccswitch_import_output="$(printf '1\ny\nimport-key\ny\ny\n' | HOME="$ccswitch_import_home" CODEX_HOME="$ccswitch_import_codex_home" TEST_OPEN_LOG="$ccswitch_import_open_log" PATH="$fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$ccswitch_import_output" "cc-switch has been launched and the current configuration is being imported." "quick start should offer and launch cc-switch import after updating local config"
assert_contains "$(cat "$ccswitch_import_open_log")" 'ccswitch://v1/import?resource=provider&app=codex' "cc-switch import should use the official deep-link entrypoint"
parsed_ccswitch_import="$(CCSWITCH_IMPORT_LOG="$ccswitch_import_open_log" python3 - <<'PY'
import json
import os
import urllib.parse

with open(os.environ["CCSWITCH_IMPORT_LOG"], "r", encoding="utf-8") as handle:
    url = handle.read().strip()

parsed = urllib.parse.urlparse(url)
params = {
    key: values[0]
    for key, values in urllib.parse.parse_qs(parsed.query).items()
}
print(json.dumps(params, ensure_ascii=False, sort_keys=True))
PY
)"
assert_contains "$parsed_ccswitch_import" '"app": "codex"' "cc-switch import should declare the codex app explicitly"
assert_contains "$parsed_ccswitch_import" '"endpoint": "https://dev.leapmotor.work/ai_api/v1"' "cc-switch import should pass the endpoint directly"
assert_contains "$parsed_ccswitch_import" '"apiKey": "import-key"' "cc-switch import should pass the collected API key directly"
assert_contains "$parsed_ccswitch_import" '"homepage": "https://dev.leapmotor.work/codex-configurator"' "cc-switch import should include the hosted help page as the homepage"
assert_contains "$parsed_ccswitch_import" '"name": "Codex 配置助手 - dev.leapmotor.work"' "cc-switch import should use a localized provider name"
if [[ "$parsed_ccswitch_import" == *'"config":'* ]]; then
  fail "cc-switch import should no longer rely on an inline Base64 config payload"
fi
if [[ "$parsed_ccswitch_import" == *'"base_url":'* ]]; then
  fail "cc-switch import should no longer emit the legacy base_url field"
fi
if [[ "$parsed_ccswitch_import" == *'"api_key":'* ]]; then
  fail "cc-switch import should no longer emit the legacy api_key field"
fi

direct_codex_import_json="$(ROOT_DIR="$ROOT_DIR" bash -lc 'source "$ROOT_DIR/scripts/main.sh"; url="$(build_ccswitch_import_url "gpt-5.4" "https://gateway.example.test" "direct-key" "codex")"; CCSWITCH_IMPORT_URL="$url" python3 - <<'"'"'PY'"'"'
import json
import os
import urllib.parse

parsed = urllib.parse.urlparse(os.environ["CCSWITCH_IMPORT_URL"])
params = {
    key: values[0]
    for key, values in urllib.parse.parse_qs(parsed.query).items()
}
print(json.dumps(params, ensure_ascii=False, sort_keys=True))
PY' )"
assert_contains "$direct_codex_import_json" '"endpoint": "https://gateway.example.test/v1"' "Codex import URLs should append /v1 when the provided endpoint is a bare gateway"
assert_contains "$direct_codex_import_json" '"name": "Codex 配置助手 - gateway.example.test"' "Codex import URLs should use the Codex-specific localized provider name"

direct_claude_import_json="$(ROOT_DIR="$ROOT_DIR" bash -lc 'source "$ROOT_DIR/scripts/main.sh"; url="$(build_ccswitch_import_url "claude-3-7-sonnet" "https://claude.example.test/base" "claude-key" "claude")"; CCSWITCH_IMPORT_URL="$url" python3 - <<'"'"'PY'"'"'
import json
import os
import urllib.parse

parsed = urllib.parse.urlparse(os.environ["CCSWITCH_IMPORT_URL"])
params = {
    key: values[0]
    for key, values in urllib.parse.parse_qs(parsed.query).items()
}
print(json.dumps(params, ensure_ascii=False, sort_keys=True))
PY' )"
assert_contains "$direct_claude_import_json" '"app": "claude"' "Claude import URLs should declare the claude app explicitly"
assert_contains "$direct_claude_import_json" '"endpoint": "https://claude.example.test/base"' "Claude import URLs should keep the original endpoint without forcing /v1"
assert_contains "$direct_claude_import_json" '"name": "Claude 配置助手 - claude.example.test"' "Claude import URLs should use the Claude-specific localized provider name"
if [[ "$direct_claude_import_json" == *'/v1"'* ]]; then
  fail "Claude import URLs should not append /v1 automatically"
fi

site_html="$(cat "$ROOT_DIR/deploy/site/index.html")"
assert_contains "$site_html" 'buildCcSwitchImportUrl' "help page should expose a client-side CCS import URL builder"
assert_contains "$site_html" 'ccswitch://v1/import' "help page should generate official CCS import deep links"
assert_contains "$site_html" 'value="codex"' "help page should let the user choose Codex imports"
assert_contains "$site_html" 'value="claude"' "help page should let the user choose Claude imports"
assert_contains "$site_html" '导入到 CCS' "help page should expose the CCS import action"

fallback_home="$workspace/fallback-home"
fallback_codex_home="$fallback_home/.codex"
fallback_catalog="$workspace/fallback-nodes.json"
fallback_fake_bin="$workspace/fallback-bin"
fallback_state_file="$workspace/fallback-curl-state.txt"
mkdir -p "$fallback_home" "$fallback_codex_home" "$fallback_fake_bin"
cat > "$fallback_catalog" <<'EOF'
[
  {
    "id": "fast-primary",
    "displayName": "Fast Primary",
    "baseURL": "https://fast-primary.example.test",
    "healthcheckPath": "/models",
    "supportsAuthValidation": true,
    "isDefault": true
  },
  {
    "id": "steady-secondary",
    "displayName": "Steady Secondary",
    "baseURL": "https://steady-secondary.example.test",
    "healthcheckPath": "/models",
    "supportsAuthValidation": true,
    "isDefault": false
  }
]
EOF
cat > "$fallback_fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
state_file="${FALLBACK_CURL_STATE_FILE:?}"
url="${@: -1}"
count=0
if [[ -f "$state_file" ]]; then
  count="$(cat "$state_file")"
fi
count=$((count + 1))
printf '%s' "$count" > "$state_file"

if [[ "$url" == *"fast-primary"* ]]; then
  if [[ "$count" -eq 1 ]]; then
    printf '200 0.010'
  else
    printf '000 999.999'
  fi
else
  printf '200 0.020'
fi
EOF
chmod +x "$fallback_fake_bin/curl"
fallback_output="$(printf '4\nfallback-key\ny\n9\n' | HOME="$fallback_home" CODEX_HOME="$fallback_codex_home" CODEX_CONFIG_ENDPOINT_CATALOG="$fallback_catalog" FALLBACK_CURL_STATE_FILE="$fallback_state_file" PATH="$fallback_fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh" 2>&1)"
assert_contains "$fallback_output" "Will try the next speed-tested endpoint" "configure flow should explain when it falls back to the next endpoint"
fallback_toml="$(cat "$fallback_codex_home/config.toml")"
assert_contains "$fallback_toml" 'endpoint = "https://steady-secondary.example.test"' "configure flow should fall back to the next reachable endpoint when the fastest endpoint fails verification"
