#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$ROOT_DIR/tests"

for test_file in "$TEST_DIR"/shell/*.sh; do
  [[ -f "$test_file" ]] || continue
  echo "Running $(basename "$test_file")"
  bash "$test_file"
done
