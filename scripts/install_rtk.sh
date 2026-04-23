#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/ui.sh"

detect_rtk() {
  command -v rtk >/dev/null 2>&1
}

detect_homebrew() {
  command -v brew >/dev/null 2>&1
}

install_rtk_via_homebrew() {
  local install_output=""

  echo "$(msg RTK_INSTALLING_VIA_BREW)"

  if ! install_output=$(brew install rtk 2>&1); then
    echo "$(msg RTK_INSTALL_FAILED)" >&2
    echo "$install_output" >&2
    return 1
  fi

  echo "$(msg RTK_INSTALLED)"
  return 0
}

install_rtk_via_script() {
  local install_output=""

  echo "$(msg RTK_INSTALLING_VIA_SCRIPT)"

  if ! install_output=$(curl -fsSL https://raw.githubusercontent.com/reachingforthejack/rtk/main/install.sh | bash 2>&1); then
    echo "$(msg RTK_INSTALL_FAILED)" >&2
    echo "$install_output" >&2
    return 1
  fi

  echo "$(msg RTK_INSTALLED)"
  return 0
}

initialize_rtk_for_codex() {
  local init_output=""

  echo "$(msg RTK_INITIALIZING)"

  if ! init_output=$(rtk init -g --codex 2>&1); then
    echo "$(msg RTK_INIT_FAILED)" >&2
    echo "$init_output" >&2
    return 1
  fi

  echo "$(msg RTK_INITIALIZED)"
  return 0
}

show_rtk_verification_guide() {
  echo ""
  echo "$(msg RTK_VERIFICATION_GUIDE)"
  echo ""
  echo "  rtk init --show"
  echo "  rtk gain"
  echo ""
  echo "$(msg RTK_RESTART_CODEX)"
  echo ""
}

install_rtk_flow() {
  if detect_rtk; then
    echo "$(msg RTK_ALREADY_INSTALLED)"
    rtk --version || true
    return 0
  fi

  # Ask user if they want to install RTK
  echo ""
  echo "$(msg RTK_OPTIONAL_PROMPT)"
  echo ""
  echo "$(msg RTK_BENEFIT_EXPLANATION)"
  echo ""

  local choice=""
  read -r -p "$(msg RTK_INSTALL_QUESTION) [y/N]: " choice

  case "$choice" in
    [yY]|[yY][eE][sS])
      ;;
    *)
      echo "$(msg RTK_SKIPPED)"
      return 0
      ;;
  esac

  # Try Homebrew first, then fallback to script
  if detect_homebrew; then
    if install_rtk_via_homebrew; then
      if initialize_rtk_for_codex; then
        show_rtk_verification_guide
        return 0
      fi
      return 1
    fi
  fi

  # Fallback to script installation
  if install_rtk_via_script; then
    if initialize_rtk_for_codex; then
      show_rtk_verification_guide
      return 0
    fi
    return 1
  fi

  return 1
}

# Allow sourcing this script without running
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  install_rtk_flow
fi
