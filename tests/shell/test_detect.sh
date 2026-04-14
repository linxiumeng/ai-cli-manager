#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/detect.sh"

temp_root="$(mktemp -d)"
trap 'rm -rf "$temp_root"' EXIT

fake_bin="$temp_root/bin"
mkdir -p "$fake_bin"

for command_name in codex node npm; do
  cat > "$fake_bin/$command_name" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
  chmod +x "$fake_bin/$command_name"
done

PATH="$fake_bin:$PATH"
output="$(collect_environment_summary)"

assert_contains "$output" "codex=present" "environment summary should detect codex"
assert_contains "$output" "node=present" "environment summary should detect node"
assert_contains "$output" "npm=present" "environment summary should detect npm"
