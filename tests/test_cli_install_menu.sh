#!/usr/bin/env bash
# Test script for CLI installation menu

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "Testing CLI installation menu..."
echo ""

# Test 1: Check if new install scripts exist
echo "Test 1: Checking if install scripts exist..."
if [[ -f "$PROJECT_ROOT/scripts/install_claude.sh" ]]; then
  echo "✓ install_claude.sh exists"
else
  echo "✗ install_claude.sh not found"
  exit 1
fi

if [[ -f "$PROJECT_ROOT/scripts/install_gemini.sh" ]]; then
  echo "✓ install_gemini.sh exists"
else
  echo "✗ install_gemini.sh not found"
  exit 1
fi
echo ""

# Test 2: Check if functions are defined
echo "Test 2: Checking if functions are defined..."
source "$PROJECT_ROOT/scripts/install_claude.sh"
if declare -f ensure_claude_installed >/dev/null 2>&1; then
  echo "✓ ensure_claude_installed function is defined"
else
  echo "✗ ensure_claude_installed function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/install_gemini.sh"
if declare -f ensure_gemini_installed >/dev/null 2>&1; then
  echo "✓ ensure_gemini_installed function is defined"
else
  echo "✗ ensure_gemini_installed function not found"
  exit 1
fi
echo ""

# Test 3: Check if language files have new messages
echo "Test 3: Checking language files..."
if grep -q "MSG_MENU_INSTALL_CLAUDE" "$PROJECT_ROOT/scripts/i18n/zh_CN.sh"; then
  echo "✓ Chinese language file updated"
else
  echo "✗ Chinese language file missing new messages"
  exit 1
fi

if grep -q "MSG_MENU_INSTALL_CLAUDE" "$PROJECT_ROOT/scripts/i18n/en_US.sh"; then
  echo "✓ English language file updated"
else
  echo "✗ English language file missing new messages"
  exit 1
fi
echo ""

# Test 4: Check if ui.sh has new menu function
echo "Test 4: Checking UI functions..."
if grep -q "print_install_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ print_install_submenu function exists in ui.sh"
else
  echo "✗ print_install_submenu function not found in ui.sh"
  exit 1
fi
echo ""

# Test 5: Check if main.sh has submenu handler
echo "Test 5: Checking main.sh integration..."
if grep -q "install_cli_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ install_cli_submenu function exists in main.sh"
else
  echo "✗ install_cli_submenu function not found in main.sh"
  exit 1
fi
echo ""

echo "=========================================="
echo "✓ All tests passed!"
echo "=========================================="
echo ""
echo "The CLI installation menu has been successfully added."
echo "You can now install Codex, Claude, and Gemini CLI tools from the menu."
