#!/usr/bin/env bash
set -euo pipefail

# Fix Python locale encoding issues
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$ROOT_DIR/tests"
ran_count=0
ps_runner=""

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

if command -v pwsh >/dev/null 2>&1; then
  ps_runner="pwsh"
elif command -v powershell >/dev/null 2>&1; then
  ps_runner="powershell"
fi

if [[ -n "$ps_runner" ]]; then
  for test_file in "$TEST_DIR"/powershell/*.ps1; do
    [[ -f "$test_file" ]] || continue
    echo "Running $(basename "$test_file")"
    "$ps_runner" -NoProfile -File "$test_file"
  done
else
  echo "Skipping PowerShell smoke tests (no pwsh or powershell found)"
fi
