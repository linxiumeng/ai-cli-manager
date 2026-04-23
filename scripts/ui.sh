#!/usr/bin/env bash
set -euo pipefail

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

  visible_width="$(python3 - "$text" <<'PY'
import sys
import unicodedata

text = sys.argv[1]
width = 0
for ch in text:
    if unicodedata.east_asian_width(ch) in ("W", "F"):
        width += 2
    else:
        width += 1
print(width)
PY
)"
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
3. $(msg MENU_INSTALL)
4. $(msg MENU_CONFIGURE)
5. $(msg MENU_MANUAL)
6. $(msg MENU_BACKUP)
7. $(msg MENU_RESTORE)
8. $(msg MENU_LANGUAGE)
9. $(msg MENU_EXIT)
EOF
}
