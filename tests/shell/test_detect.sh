#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/detect.sh"

temp_root="$(mktemp -d)"
trap 'rm -rf "$temp_root"' EXIT

fake_bin="$temp_root/bin"
fake_home="$temp_root/home"
fake_codex_home="$temp_root/custom-codex"
fake_ccswitch_home="$fake_home/.cc-switch"
mkdir -p "$fake_bin"
mkdir -p "$fake_home"
mkdir -p "$fake_codex_home"
mkdir -p "$fake_ccswitch_home"

for command_name in codex node npm; do
  cat > "$fake_bin/$command_name" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
  chmod +x "$fake_bin/$command_name"
done

PATH="$fake_bin:$PATH"
HOME="$fake_home"
CODEX_HOME="$fake_codex_home"
output="$(collect_environment_summary)"

assert_contains "$output" "os=" "environment summary should include OS"
assert_contains "$output" "arch=" "environment summary should include architecture"
assert_contains "$output" "shell=" "environment summary should include shell"
assert_contains "$output" "codex=present" "environment summary should detect codex"
assert_contains "$output" "node=present" "environment summary should detect node"
assert_contains "$output" "npm=present" "environment summary should detect npm"
assert_contains "$output" "codex_dir=present" "environment summary should detect Codex home"
assert_contains "$output" "ccswitch=present" "environment summary should detect cc-switch"

STATE_ROOT="$temp_root/state"
STATE_FILE="$STATE_ROOT/state.json"

set_language "zh_CN"
save_language_preference
set_language "en_US"
init_language

assert_eq "zh_CN" "$CURRENT_LANGUAGE" "init_language should restore saved language"

cat > "$STATE_FILE" <<'EOF'
{
  "metadata": {
    "language": "en_US"
  },
  "language": "zh_CN"
}
EOF

assert_eq "zh_CN" "$(load_saved_language)" "load_saved_language should read only top-level language"

cat > "$STATE_FILE" <<'EOF'
{
  "language": "en_US",
  "theme": "dark",
  "metadata": {
    "language": "en_US"
  }
}
EOF

set_language "zh_CN"
save_language_preference

assert_eq "dark" "$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["theme"])' "$STATE_FILE")" "save_language_preference should preserve unrelated top-level fields"
