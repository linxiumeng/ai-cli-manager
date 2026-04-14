#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

output="$(bash "$ROOT_DIR/bootstrap/install.sh")"
assert_contains "$output" "Bootstrap ready" "bootstrap stub should print readiness"
assert_contains "$output" "Project root: $ROOT_DIR" "bootstrap stub should print project root"

streamed_output="$(cd "$ROOT_DIR" && cat "$ROOT_DIR/bootstrap/install.sh" | bash)"
assert_contains "$streamed_output" "Bootstrap ready" "streamed bootstrap should print readiness"
assert_contains "$streamed_output" "Project root: $ROOT_DIR" "streamed bootstrap should print project root fallback"

temp_root="$(mktemp -d)"
trap 'rm -rf "$temp_root"' EXIT
mkdir -p "$temp_root/tests/shell"
cp "$ROOT_DIR/tests/run.sh" "$temp_root/tests/run.sh"
chmod +x "$temp_root/tests/run.sh"

set +e
empty_run_output="$("$temp_root/tests/run.sh" 2>&1)"
empty_run_status=$?
set -e

[[ $empty_run_status -ne 0 ]] || fail "test runner should fail when no shell tests are present"
assert_contains "$empty_run_output" "No shell tests found" "test runner should explain empty shell test failure"

runner_root="$(mktemp -d)"
trap 'rm -rf "$temp_root" "$runner_root"' EXIT
mkdir -p "$runner_root/bootstrap" "$runner_root/tests/shell" "$runner_root/tests/powershell"
cp "$ROOT_DIR/bootstrap/install.ps1" "$runner_root/bootstrap/install.ps1"
cp "$ROOT_DIR/tests/run.sh" "$runner_root/tests/run.sh"
cp "$ROOT_DIR/tests/powershell/test_bootstrap_stub.ps1" "$runner_root/tests/powershell/test_bootstrap_stub.ps1"
cat > "$runner_root/tests/shell/test_dummy.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "dummy shell test"
EOF
chmod +x "$runner_root/tests/run.sh" "$runner_root/tests/shell/test_dummy.sh"

set +e
runner_output="$(cd "$runner_root" && ./tests/run.sh 2>&1)"
runner_status=$?
set -e

[[ $runner_status -eq 0 ]] || fail "task 1 test runner should pass in the project scaffold"
if command -v pwsh >/dev/null 2>&1 || command -v powershell >/dev/null 2>&1; then
  assert_contains "$runner_output" "Running test_bootstrap_stub.ps1" "test runner should execute PowerShell smoke tests when available"
else
  assert_contains "$runner_output" "Skipping PowerShell smoke tests" "test runner should explain when PowerShell smoke tests are skipped"
fi
