#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

output="$(bash "$ROOT_DIR/bootstrap/install.sh")"
assert_contains "$output" "Bootstrap ready" "bootstrap stub should print readiness"
assert_contains "$output" "Project root: $ROOT_DIR" "bootstrap stub should print project root"
