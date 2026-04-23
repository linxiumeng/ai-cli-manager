#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/config.sh"

preview="$(render_config_toml $'model = "gpt-4.1"\nendpoint = "https://old.invalid"\n\n[profile]\nmodel = "nested-model"\nendpoint = "https://nested.invalid"\nname = "keep-me"\n' "gpt-5.4" "https://example-primary.invalid")"
assert_contains "$preview" 'model = "gpt-5.4"' "config preview should update model"
assert_contains "$preview" 'endpoint = "https://example-primary.invalid"' "config preview should set endpoint"
assert_contains "$preview" '[profile]' "config preview should preserve nested sections"
assert_contains "$preview" 'model = "nested-model"' "config preview should preserve nested model key"
assert_contains "$preview" 'endpoint = "https://nested.invalid"' "config preview should preserve nested endpoint key"
assert_contains "$preview" 'name = "keep-me"' "config preview should preserve unrelated keys"

proxy_config_preview="$(render_config_toml $'model = "gpt-4.1"\nendpoint = "https://old.invalid"\nmodel_provider = "yunyi"\nother = "keep"\n\n[model_providers.yunyi]\nbase_url = "http://127.0.0.1:15721/v1"\nexperimental_bearer_token = "secret"\n\n[features]\nmulti_agent = true\n' "gpt-5.4" "https://example-primary.invalid")"
assert_contains "$proxy_config_preview" 'other = "keep"' "config preview should preserve unrelated top-level keys when sanitizing old proxy config"
assert_contains "$proxy_config_preview" '[features]' "config preview should preserve unrelated tables when sanitizing old proxy config"
[[ "$proxy_config_preview" != *'model_provider = "yunyi"'* ]] || fail "config preview should remove stale top-level model_provider when switching to direct endpoint mode"
[[ "$proxy_config_preview" != *'[model_providers.yunyi]'* ]] || fail "config preview should remove stale yunyi provider block when switching to direct endpoint mode"
[[ "$proxy_config_preview" != *'127.0.0.1:15721'* ]] || fail "config preview should remove the stale localhost yunyi endpoint when switching to direct endpoint mode"

custom_provider_preview="$(render_config_toml $'model = "gpt-4.1"\nendpoint = "https://old.invalid"\nmodel_provider = "acme"\nother = "keep"\n\n[model_providers.acme]\nbase_url = "https://acme.example/v1"\napi_style = "custom"\n\n[features]\nmulti_agent = true\n' "gpt-5.4" "https://example-primary.invalid")"
assert_contains "$custom_provider_preview" 'model_provider = "acme"' "config preview should preserve user-defined model_provider values"
assert_contains "$custom_provider_preview" '[model_providers.acme]' "config preview should preserve user-defined provider tables"
assert_contains "$custom_provider_preview" 'base_url = "https://acme.example/v1"' "config preview should preserve user-defined provider base_url values"

custom_yunyi_preview="$(render_config_toml $'model = "gpt-4.1"\nendpoint = "https://old.invalid"\nmodel_provider = "yunyi"\nother = "keep"\n\n[model_providers.yunyi]\nbase_url = "https://user-managed.example/v1"\napi_style = "custom"\n' "gpt-5.4" "https://example-primary.invalid")"
assert_contains "$custom_yunyi_preview" 'model_provider = "yunyi"' "config preview should preserve user-defined yunyi providers when they are not the stale localhost proxy"
assert_contains "$custom_yunyi_preview" 'base_url = "https://user-managed.example/v1"' "config preview should preserve non-stale yunyi provider endpoints"

auth_preview="$(render_auth_json '{"apiKey":"old","token":"old","region":"us","nested":{"x":1},"auth_mode":"chatgpt","OPENAI_API_KEY":"PROXY_MANAGED","tokens":{"access_token":"old"}}' 'sk-new')"
assert_contains "$auth_preview" '"apiKey":"sk-new"' "auth preview should update apiKey"
assert_contains "$auth_preview" '"token":"sk-new"' "auth preview should mirror token when present"
assert_contains "$auth_preview" '"region":"us"' "auth preview should preserve unrelated top-level keys"
assert_contains "$auth_preview" '"nested":{"x":1}' "auth preview should preserve nested keys"
assert_contains "$auth_preview" '"auth_mode":"apikey"' "auth preview should switch auth_mode to apikey when an API key is provided"
[[ "$auth_preview" != *'"OPENAI_API_KEY"'* ]] || fail "auth preview should remove stale OPENAI_API_KEY when switching to API key auth"
[[ "$auth_preview" != *'"tokens"'* ]] || fail "auth preview should remove stale chatgpt token payloads when switching to API key auth"

custom_auth_preview="$(render_auth_json '{"apiKey":"old","token":"keep-token","region":"eu","auth_mode":"custom-service","OPENAI_API_KEY":"user-managed","tokens":{"custom":1}}' 'sk-next')"
assert_contains "$custom_auth_preview" '"apiKey":"sk-next"' "auth preview should still update apiKey for custom auth payloads"
assert_contains "$custom_auth_preview" '"token":"keep-token"' "auth preview should preserve custom token values when the payload is not our stale chatgpt session"
assert_contains "$custom_auth_preview" '"auth_mode":"custom-service"' "auth preview should preserve custom auth_mode values"
assert_contains "$custom_auth_preview" '"OPENAI_API_KEY":"user-managed"' "auth preview should preserve custom OPENAI_API_KEY values"
assert_contains "$custom_auth_preview" '"tokens":{"custom":1}' "auth preview should preserve custom token payloads"

auth_without_token="$(render_auth_json '{"apiKey":"old","region":"eu"}' 'sk-next')"
assert_contains "$auth_without_token" '"apiKey":"sk-next"' "auth preview should update apiKey without token"
assert_contains "$auth_without_token" '"region":"eu"' "auth preview should preserve keys without token"
[[ "$auth_without_token" != *'"auth_mode"'* ]] || fail "auth preview should not add auth_mode to otherwise custom payloads"
[[ "$auth_without_token" != *'"token"'* ]] || fail "auth preview should not add token when missing"

if render_auth_json '{"apiKey":' 'sk-bad' >/dev/null 2>&1; then
  fail "render_auth_json should reject malformed JSON"
fi

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
codex_dir="$workspace/.codex"
mkdir -p "$codex_dir"
printf 'model = "old-model"\nendpoint = "https://old.invalid"\n' > "$codex_dir/config.toml"
printf '{"apiKey":"old-auth"}\n' > "$codex_dir/auth.json"

fake_bin="$workspace/fake-bin"
mkdir -p "$fake_bin"
real_cp="$(command -v cp)"
cat > "$fake_bin/cp" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${FAIL_ON_BASENAME:-}" == "${1##*/}" ]]; then
  if [[ "${FAIL_WRITE_PARTIAL:-}" == "1" ]]; then
    printf 'PARTIAL_WRITE\n' > "$2"
  fi
  exit 1
fi
"$REAL_CP" "$@"
EOF
chmod +x "$fake_bin/cp"

if REAL_CP="$real_cp" FAIL_ON_BASENAME="auth.json.new" PATH="$fake_bin:$PATH" write_config_files "$codex_dir" 'model = "new-model"' '{"apiKey":"new-auth"}' >/dev/null 2>&1; then
  fail "write_config_files should fail when auth write fails"
fi

config_after_failure="$(cat "$codex_dir/config.toml")"
auth_after_failure="$(cat "$codex_dir/auth.json")"
assert_contains "$config_after_failure" 'model = "old-model"' "write_config_files should roll back config when auth write fails"
assert_contains "$auth_after_failure" '"apiKey":"old-auth"' "write_config_files should roll back auth when auth write fails"

if REAL_CP="$real_cp" FAIL_ON_BASENAME="config.toml.new" FAIL_WRITE_PARTIAL="1" PATH="$fake_bin:$PATH" write_config_files "$codex_dir" 'model = "first-write-model"' '{"apiKey":"first-write-auth"}' >/dev/null 2>&1; then
  fail "write_config_files should fail when config write fails"
fi

config_after_first_write_failure="$(cat "$codex_dir/config.toml")"
auth_after_first_write_failure="$(cat "$codex_dir/auth.json")"
assert_contains "$config_after_first_write_failure" 'model = "old-model"' "write_config_files should roll back config when config write fails"
assert_contains "$auth_after_first_write_failure" '"apiKey":"old-auth"' "write_config_files should keep auth unchanged when config write fails"
