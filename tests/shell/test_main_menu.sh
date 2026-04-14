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
assert_contains "$output" "8. Exit" "main menu should include a stable English exit option"

configure_home="$workspace/configure-home"
configure_codex_home="$configure_home/.codex"
fake_bin="$workspace/fake-bin"
mkdir -p "$configure_home" "$configure_codex_home" "$fake_bin"
cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf '200 0.010'
EOF
chmod +x "$fake_bin/curl"

configure_output="$(printf '2\ngpt-5.4-mini\nsk-test\ny\n8\n' | HOME="$configure_home" CODEX_HOME="$configure_codex_home" PATH="$fake_bin:$PATH" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$configure_output" "Endpoint check:" "configure flow should test endpoint connectivity before writing"
assert_contains "$configure_output" "Configuration preview (config.toml):" "configure flow should print a config preview"
assert_contains "$configure_output" "Configuration preview (auth.json):" "configure flow should print an auth preview"
assert_contains "$configure_output" "Apply these changes? [y/N]:" "configure flow should require explicit confirmation"

configured_toml="$(cat "$configure_codex_home/config.toml")"
assert_contains "$configured_toml" 'model = "gpt-5.4-mini"' "configure flow should persist only the selected model value"
if [[ "$configured_toml" == *'Model (default: gpt-5.4):'* ]]; then
  fail "configure flow must not persist prompt text into model field"
fi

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

restore_output="$(printf '5\n1\n8\n' | HOME="$restore_home" CODEX_HOME="$restore_codex_home" LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$restore_output" "Restore completed from" "restore menu flow should restore from a selected backup"
assert_eq 'model = "restored-model"
endpoint = "https://restored.example.invalid"' "$(cat "$restore_codex_home/config.toml")" "restore flow should replace config.toml with backed-up content"
assert_eq '{"apiKey":"restored-key"}' "$(cat "$restore_codex_home/auth.json")" "restore flow should replace auth.json with backed-up content"
