#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/install_codex.sh"

temp_root="$(mktemp -d)"
trap 'rm -rf "$temp_root"' EXIT

fake_bin="$temp_root/bin"
mkdir -p "$fake_bin"

cat > "$fake_bin/npm" <<'EOF'
#!/usr/bin/env bash
echo "npm stub $*"
EOF
chmod +x "$fake_bin/npm"

PATH="$fake_bin:$PATH"

output="$(run_codex_install)"
assert_contains "$output" "npm stub install -g @openai/codex" "run_codex_install should invoke global codex installation"
