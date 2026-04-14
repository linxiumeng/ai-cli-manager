#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/ui.sh"

set_language "zh_CN"
assert_eq "欢迎使用 Codex Configurator" "$(msg WELCOME)" "Chinese welcome copy should load"

set_language "en_US"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "English welcome copy should load"
