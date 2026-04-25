#!/usr/bin/env bash
# Test script for menu restructure

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=========================================="
echo "Testing Menu Restructure"
echo "=========================================="
echo ""

# Test 1: Check main menu structure
echo "Test 1: Checking main menu structure..."
echo "Expected: 8 options + exit (0)"
menu_lines=$(grep -A 12 "^print_main_menu()" "$PROJECT_ROOT/scripts/ui.sh" | grep -c "^[0-9]" || true)
if [[ "$menu_lines" -eq 9 ]]; then
  echo "✓ Main menu has correct number of options"
else
  echo "✗ Main menu has $menu_lines options, expected 9"
  exit 1
fi
echo ""

# Test 2: Check CLI management submenu
echo "Test 2: Checking CLI management submenu..."
if grep -q "print_cli_management_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ CLI management submenu exists"
else
  echo "✗ CLI management submenu not found"
  exit 1
fi
echo ""

# Test 3: Check restore and reset submenu
echo "Test 3: Checking restore and reset submenu..."
if grep -q "print_restore_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ Restore submenu exists"
else
  echo "✗ Restore submenu not found"
  exit 1
fi
echo ""

# Test 4: Check language display
echo "Test 4: Checking language display..."
zh_lang=$(grep "MSG_MENU_LANGUAGE=" "$PROJECT_ROOT/scripts/i18n/zh_CN.sh" | head -1)
en_lang=$(grep "MSG_MENU_LANGUAGE=" "$PROJECT_ROOT/scripts/i18n/en_US.sh" | head -1)

if echo "$zh_lang" | grep -q "Switch to English"; then
  echo "✓ Chinese menu shows 'Switch to English'"
else
  echo "✗ Chinese menu language text incorrect"
  exit 1
fi

if echo "$en_lang" | grep -q "切换成中文"; then
  echo "✓ English menu shows '切换成中文'"
else
  echo "✗ English menu language text incorrect"
  exit 1
fi
echo ""

# Test 5: Check enhanced environment detection
echo "Test 5: Checking enhanced environment detection..."
if grep -q "Installed CLI Tools" "$PROJECT_ROOT/scripts/detect.sh"; then
  echo "✓ Enhanced environment detection exists"
else
  echo "✗ Enhanced environment detection not found"
  exit 1
fi
echo ""

# Test 6: Check main.sh integration
echo "Test 6: Checking main.sh integration..."
if grep -q "cli_management_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ CLI management submenu handler exists"
else
  echo "✗ CLI management submenu handler not found"
  exit 1
fi

if grep -q "restore_and_reset_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ Restore and reset submenu handler exists"
else
  echo "✗ Restore and reset submenu handler not found"
  exit 1
fi
echo ""

echo "=========================================="
echo "✓ All tests passed!"
echo "=========================================="
echo ""
echo "New menu structure (9 options):"
echo "  1. Quick start"
echo "  2. Check environment (enhanced)"
echo "  3. CLI Install & Uninstall (merged)"
echo "  4. Configure endpoint"
echo "  5. Manual config"
echo "  6. Backup"
echo "  7. Restore & Reset (merged)"
echo "  8. Switch language (improved display)"
echo "  0. Exit"
echo ""
echo "Improvements:"
echo "  ✓ Merged install/update/uninstall into one menu"
echo "  ✓ Merged restore/reset into one menu"
echo "  ✓ Enhanced environment detection with versions"
echo "  ✓ Language switch shows target language"
echo "  ✓ Reduced from 12 to 9 options"
