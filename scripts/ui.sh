#!/usr/bin/env bash
set -euo pipefail

msg() {
  local key="${1:-}"
  local variable="MSG_${key}"

  printf '%s\n' "${!variable:-$key}"
}

print_main_menu() {
  cat <<EOF
1. $(msg MENU_INSTALL)
2. $(msg MENU_CONFIGURE)
3. $(msg MENU_TEST)
4. $(msg MENU_BACKUP)
5. $(msg MENU_RESTORE)
6. $(msg MENU_LANGUAGE)
7. $(msg MENU_ENV)
8. $(msg MENU_EXIT)
EOF
}
