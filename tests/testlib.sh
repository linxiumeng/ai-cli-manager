#!/usr/bin/env bash
set -euo pipefail

# Fix Python locale encoding issues
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local message="$3"
  [[ "$expected" == "$actual" ]] || fail "$message (expected: $expected, actual: $actual)"
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local message="$3"
  [[ "$haystack" == *"$needle"* ]] || fail "$message (missing: $needle)"
}

assert_true() {
  local actual="$1"
  local message="$2"
  [[ "$actual" == "0" ]] || fail "$message"
}
