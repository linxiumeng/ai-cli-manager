#!/usr/bin/env bash
set -euo pipefail

# Source bash utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/bash_utils.sh"

msg() {
  local key="${1:-}"
  local variable="MSG_${key}"

  printf '%s\n' "${!variable:-$key}"
}

supports_color() {
  [[ -t 1 && "${TERM:-}" != "dumb" ]]
}

color_text() {
  local code="$1"
  local text="$2"

  if supports_color; then
    printf '\033[%sm%s\033[0m\n' "$code" "$text"
  else
    printf '%s\n' "$text"
  fi
}

pad_banner_line() {
  local text="$1"
  local width=52
  local visible_width=""
  local padding=0

  # Use bash_utils function to calculate display width
  visible_width="$(calculate_display_width "$text")"

  padding=$((width - visible_width))
  if (( padding < 0 )); then
    padding=0
  fi

  printf '║ %s%*s║\n' "$text" "$padding" ""
}

print_welcome_banner() {
  color_text "1;36" "╔══════════════════════════════════════════════════════╗"
  color_text "1;35" "$(pad_banner_line "$(msg BANNER_TITLE)")"
  color_text "1;34" "$(pad_banner_line "$(msg BANNER_SUBTITLE)")"
  color_text "1;32" "$(pad_banner_line "$(msg BANNER_HINT)")"
  color_text "1;33" "$(pad_banner_line "$(msg BANNER_FOOTER)")"
  color_text "1;36" "╚══════════════════════════════════════════════════════╝"
}

print_main_menu() {
  cat <<EOF
1. $(msg MENU_QUICK)
2. $(msg MENU_ENV)
3. $(msg MENU_CLI_MANAGEMENT)
4. $(msg MENU_TEST_ENDPOINT)
5. $(msg MENU_CONFIGURE)
6. $(msg MENU_MANUAL)
7. $(msg MENU_BACKUP)
8. $(msg MENU_RESTORE)
9. $(msg MENU_LANGUAGE)
0. $(msg MENU_EXIT)
EOF
}

print_cli_management_submenu() {
  cat <<EOF

$(msg CLI_MANAGEMENT_SUBMENU_TITLE)
1. $(msg MENU_CLI_INSTALL)
2. $(msg MENU_CLI_UPDATE)
3. $(msg MENU_CLI_UNINSTALL)
0. $(msg MENU_CLI_BACK)
EOF
}

print_restore_submenu() {
  cat <<EOF

$(msg RESTORE_SUBMENU_TITLE)
1. $(msg MENU_RESTORE_FROM_BACKUP)
2. $(msg MENU_RESTORE_TO_DEFAULT)
0. $(msg MENU_RESTORE_BACK)
EOF
}

print_install_submenu() {
  cat <<EOF

$(msg INSTALL_SUBMENU_TITLE)
1. $(msg MENU_INSTALL_CODEX)
2. $(msg MENU_INSTALL_CLAUDE)
3. $(msg MENU_INSTALL_GEMINI)
4. $(msg MENU_INSTALL_ALL)
0. $(msg MENU_INSTALL_BACK)
EOF
}

print_uninstall_submenu() {
  cat <<EOF

$(msg UNINSTALL_SUBMENU_TITLE)
1. $(msg MENU_UNINSTALL_CODEX)
2. $(msg MENU_UNINSTALL_CLAUDE)
3. $(msg MENU_UNINSTALL_GEMINI)
4. $(msg MENU_UNINSTALL_ALL)
0. $(msg MENU_UNINSTALL_BACK)
EOF
}

print_update_submenu() {
  cat <<EOF

$(msg UPDATE_SUBMENU_TITLE)
1. $(msg MENU_UPDATE_CODEX)
2. $(msg MENU_UPDATE_CLAUDE)
3. $(msg MENU_UPDATE_GEMINI)
4. $(msg MENU_UPDATE_ALL)
0. $(msg MENU_UPDATE_BACK)
EOF
}

print_reset_submenu() {
  cat <<EOF

$(msg RESET_SUBMENU_TITLE)
1. $(msg MENU_RESET_CODEX)
2. $(msg MENU_RESET_CCSWITCH)
3. $(msg MENU_RESET_ALL)
0. $(msg MENU_RESET_BACK)
EOF
}
