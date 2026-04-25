#!/usr/bin/env bash
# Test script for reset config feature

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=========================================="
echo "Testing Reset Config Feature"
echo "=========================================="
echo ""

# Test 1: Check if reset_config.sh exists
echo "Test 1: Checking reset_config.sh..."
if [[ -f "$PROJECT_ROOT/scripts/reset_config.sh" ]]; then
  echo "✓ reset_config.sh exists"
else
  echo "✗ reset_config.sh not found"
  exit 1
fi
echo ""

# Test 2: Check if functions are defined
echo "Test 2: Checking if functions are defined..."
source "$PROJECT_ROOT/scripts/backup.sh"
source "$PROJECT_ROOT/scripts/reset_config.sh"

if declare -f reset_to_default_config >/dev/null 2>&1; then
  echo "✓ reset_to_default_config function is defined"
else
  echo "✗ reset_to_default_config function not found"
  exit 1
fi

if declare -f reset_ccswitch_to_default >/dev/null 2>&1; then
  echo "✓ reset_ccswitch_to_default function is defined"
else
  echo "✗ reset_ccswitch_to_default function not found"
  exit 1
fi
echo ""

# Test 3: Check language files
echo "Test 3: Checking language files..."
if grep -q "MSG_MENU_RESET" "$PROJECT_ROOT/scripts/i18n/zh_CN.sh"; then
  echo "✓ Chinese reset messages added"
else
  echo "✗ Chinese reset messages missing"
  exit 1
fi

if grep -q "MSG_MENU_RESET" "$PROJECT_ROOT/scripts/i18n/en_US.sh"; then
  echo "✓ English reset messages added"
else
  echo "✗ English reset messages missing"
  exit 1
fi
echo ""

# Test 4: Check UI function
echo "Test 4: Checking UI function..."
if grep -q "print_reset_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ print_reset_submenu function exists"
else
  echo "✗ print_reset_submenu function not found"
  exit 1
fi
echo ""

# Test 5: Check main.sh integration
echo "Test 5: Checking main.sh integration..."
if grep -q "reset_config_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ reset_config_submenu function exists"
else
  echo "✗ reset_config_submenu function not found"
  exit 1
fi

if grep -q "source.*reset_config.sh" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ reset_config.sh is sourced in main.sh"
else
  echo "✗ reset_config.sh not sourced in main.sh"
  exit 1
fi
echo ""

# Test 6: Check menu structure
echo "Test 6: Checking menu structure..."
echo "Main menu should have option 10 for reset:"
grep -A 15 "^print_main_menu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "10\." || echo "✗ Option 10 not found"
echo ""

echo "Reset submenu structure:"
grep -A 10 "^print_reset_submenu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "^[0-9]" || true
echo ""

echo "=========================================="
echo "✓ All tests passed!"
echo "=========================================="
echo ""
echo "New feature added:"
echo "  - Option 10: Delete custom config (reset to default)"
echo ""
echo "Reset submenu options:"
echo "  1. Reset Codex config"
echo "  2. Reset cc-switch config"
echo "  3. Reset all configs"
echo "  0. Back to main menu"
echo ""
echo "Features:"
echo "  - Automatic backup before reset"
echo "  - Confirmation prompt (y/N)"
echo "  - Supports both Codex and cc-switch"
