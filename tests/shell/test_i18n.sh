#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/ui.sh"

set_language "zh_CN"
assert_eq "欢迎使用 Codex Configurator" "$(msg WELCOME)" "Chinese welcome copy should load"
zh_menu="$(print_main_menu)"
assert_contains "$zh_menu" "1. 安装 Codex" "Chinese menu should translate install label"
assert_contains "$zh_menu" "8. 退出" "Chinese menu should translate exit label"

set_language "en_US"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "English welcome copy should load"

set_language "../common"
assert_eq "en_US" "$CURRENT_LANGUAGE" "Invalid locale should fall back to English"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "Invalid locale should load English welcome copy"

MSG_TEST_ONLY="stale-value"
set_language "zh_CN"
assert_eq "TEST_ONLY" "$(msg TEST_ONLY)" "Switching locales should clear stale MSG_ variables"
