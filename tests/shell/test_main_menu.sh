#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

output="$(printf '8\n' | LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$output" "Welcome" "main menu should display welcome text"
assert_contains "$output" "Exit" "main menu should include exit option"
