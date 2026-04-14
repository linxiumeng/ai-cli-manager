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
