#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/ui.sh"

last_unicode_char() {
  python3 - "$1" <<'PY'
import sys
text = sys.argv[1]
print(text[-1] if text else "")
PY
}

set_language "zh_CN"
assert_eq "欢迎使用 Codex Configurator" "$(msg WELCOME)" "Chinese welcome copy should load"
assert_contains "$(msg API_KEY_PROMPT)" "请填入购买的卡券" "Chinese API key prompt should explain what to paste"
zh_menu="$(print_main_menu)"
assert_contains "$zh_menu" "1. 一键速通（新手直接选这个）" "Chinese menu should place quick start first"
assert_contains "$zh_menu" "2. 检测当前环境" "Chinese menu should place environment detection after quick start"
assert_contains "$zh_menu" "3. 安装 Codex（若未安装）" "Chinese menu should annotate install option"
assert_contains "$zh_menu" "4. 配置节点与测速" "Chinese configure label should merge endpoint test"
assert_contains "$zh_menu" "5. 手动添加配置（高级 / cc-switch）" "Chinese menu should expose the manual target configuration option"
assert_contains "$zh_menu" "9. 退出" "Chinese menu should translate exit label"

set_language "en_US"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "English welcome copy should load"
assert_contains "$(msg API_KEY_PROMPT)" "purchased API key" "English API key prompt should explain what to paste"

zh_banner_line_1="$(pad_banner_line "$(msg BANNER_TITLE)")"
zh_banner_line_2="$(pad_banner_line "$(msg BANNER_SUBTITLE)")"
zh_banner_line_3="$(pad_banner_line "$(msg BANNER_HINT)")"
zh_banner_line_4="$(pad_banner_line "$(msg BANNER_FOOTER)")"

assert_contains "$zh_banner_line_1" "║" "Chinese banner title line should include the left border"
assert_contains "$zh_banner_line_2" "║" "Chinese banner subtitle line should include the left border"
assert_contains "$zh_banner_line_3" "║" "Chinese banner hint line should include the left border"
assert_contains "$zh_banner_line_4" "║" "Chinese banner footer line should include the left border"
assert_eq "║" "$(last_unicode_char "$zh_banner_line_1")" "Chinese banner title line should end with a right border"
assert_eq "║" "$(last_unicode_char "$zh_banner_line_2")" "Chinese banner subtitle line should end with a right border"
assert_eq "║" "$(last_unicode_char "$zh_banner_line_3")" "Chinese banner hint line should end with a right border"
assert_eq "║" "$(last_unicode_char "$zh_banner_line_4")" "Chinese banner footer line should end with a right border"

set_language "../common"
assert_eq "en_US" "$CURRENT_LANGUAGE" "Invalid locale should fall back to English"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "Invalid locale should load English welcome copy"

MSG_TEST_ONLY="stale-value"
set_language "zh_CN"
assert_eq "TEST_ONLY" "$(msg TEST_ONLY)" "Switching locales should clear stale MSG_ variables"
