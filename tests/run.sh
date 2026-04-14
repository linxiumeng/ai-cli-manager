#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$ROOT_DIR/tests"
ran_count=0

for test_file in "$TEST_DIR"/shell/*.sh; do
  [[ -f "$test_file" ]] || continue
  ran_count=$((ran_count + 1))
  echo "Running $(basename "$test_file")"
  bash "$test_file"
done

if [[ $ran_count -eq 0 ]]; then
  echo "No shell tests found in $TEST_DIR/shell" >&2
  exit 1
fi
