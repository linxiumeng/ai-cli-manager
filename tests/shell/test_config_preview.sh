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

auth_preview="$(render_auth_json '{"apiKey":"old","token":"old","region":"us","nested":{"x":1}}' 'sk-new')"
assert_contains "$auth_preview" '"apiKey":"sk-new"' "auth preview should update apiKey"
assert_contains "$auth_preview" '"token":"sk-new"' "auth preview should mirror token when present"
assert_contains "$auth_preview" '"region":"us"' "auth preview should preserve unrelated top-level keys"
assert_contains "$auth_preview" '"nested":{"x":1}' "auth preview should preserve nested keys"

auth_without_token="$(render_auth_json '{"apiKey":"old","region":"eu"}' 'sk-next')"
assert_contains "$auth_without_token" '"apiKey":"sk-next"' "auth preview should update apiKey without token"
assert_contains "$auth_without_token" '"region":"eu"' "auth preview should preserve keys without token"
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
