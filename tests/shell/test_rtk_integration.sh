#!/usr/bin/env bash
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/.." && pwd)"

# shellcheck disable=SC1091
source "$TEST_DIR/testlib.sh"

# Mock rtk command
mock_rtk() {
  case "${1:-}" in
    --version)
      echo "rtk 0.1.0"
      return 0
      ;;
    init)
      if [[ "${2:-}" == "-g" && "${3:-}" == "--codex" ]]; then
        echo "RTK initialized for Codex"
        return 0
      fi
      return 1
      ;;
    *)
      return 1
      ;;
  esac
}

test_detect_rtk_not_installed() {
  (
    # Create a clean environment without rtk
    cd "$ROOT_DIR"
    # shellcheck disable=SC1091
    source scripts/install_rtk.sh

    # Override PATH to exclude rtk
    local old_path="$PATH"
    export PATH="/usr/bin:/bin"

    if command -v rtk >/dev/null 2>&1; then
      # rtk is actually installed, skip this test
      echo "SKIP: rtk is installed on this system"
      return 0
    fi

    if detect_rtk; then
      fail "detect_rtk should return false when rtk is not installed"
    fi

    export PATH="$old_path"
  )
}

test_detect_rtk_installed() {
  (
    export -f mock_rtk
    alias rtk=mock_rtk
    cd "$ROOT_DIR"
    # shellcheck disable=SC1091
    source scripts/install_rtk.sh
    if ! command -v rtk >/dev/null 2>&1; then
      echo "SKIP: rtk not available for testing"
      return 0
    fi
  )
}

test_rtk_messages_exist() {
  (
    cd "$ROOT_DIR"
    # shellcheck disable=SC1091
    source scripts/common.sh
    set_language "en_US"

    local required_keys=(
      "RTK_ALREADY_INSTALLED"
      "RTK_OPTIONAL_PROMPT"
      "RTK_BENEFIT_EXPLANATION"
      "RTK_INSTALL_QUESTION"
      "RTK_SKIPPED"
      "RTK_INSTALLING_VIA_BREW"
      "RTK_INSTALLED"
      "RTK_INSTALL_FAILED"
      "RTK_INITIALIZING"
      "RTK_INITIALIZED"
      "RTK_INIT_FAILED"
      "RTK_VERIFICATION_GUIDE"
      "RTK_RESTART_CODEX"
    )

    for key in "${required_keys[@]}"; do
      local var_name="MSG_$key"
      if [[ -z "${!var_name:-}" ]]; then
        fail "Missing i18n message: $key"
      fi
    done
  )
}

test_rtk_script_is_executable() {
  local script_path="$ROOT_DIR/scripts/install_rtk.sh"
  if [[ ! -x "$script_path" ]]; then
    fail "install_rtk.sh should be executable"
  fi
}

test_rtk_script_can_be_sourced() {
  (
    cd "$ROOT_DIR"
    # shellcheck disable=SC1091
    source scripts/install_rtk.sh
    if ! declare -f detect_rtk >/dev/null; then
      fail "detect_rtk function should be available after sourcing"
    fi
    if ! declare -f install_rtk_flow >/dev/null; then
      fail "install_rtk_flow function should be available after sourcing"
    fi
  )
}

echo "Running RTK integration tests..."
test_detect_rtk_not_installed
test_detect_rtk_installed
test_rtk_messages_exist
test_rtk_script_is_executable
test_rtk_script_can_be_sourced
echo "All RTK integration tests passed."
