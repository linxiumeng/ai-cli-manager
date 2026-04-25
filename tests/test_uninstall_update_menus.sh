#!/usr/bin/env bash
# Test script for uninstall and update menus

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=========================================="
echo "Testing Uninstall and Update Menus"
echo "=========================================="
echo ""

# Test 1: Check if uninstall scripts exist
echo "Test 1: Checking uninstall scripts..."
for script in uninstall_codex.sh uninstall_claude.sh uninstall_gemini.sh; do
  if [[ -f "$PROJECT_ROOT/scripts/$script" ]]; then
    echo "✓ $script exists"
  else
    echo "✗ $script not found"
    exit 1
  fi
done
echo ""

# Test 2: Check if update scripts exist
echo "Test 2: Checking update scripts..."
for script in update_codex.sh update_claude.sh update_gemini.sh; do
  if [[ -f "$PROJECT_ROOT/scripts/$script" ]]; then
    echo "✓ $script exists"
  else
    echo "✗ $script not found"
    exit 1
  fi
done
echo ""

# Test 3: Check if functions are defined
echo "Test 3: Checking if functions are defined..."

source "$PROJECT_ROOT/scripts/uninstall_codex.sh"
if declare -f uninstall_codex >/dev/null 2>&1; then
  echo "✓ uninstall_codex function is defined"
else
  echo "✗ uninstall_codex function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/uninstall_claude.sh"
if declare -f uninstall_claude >/dev/null 2>&1; then
  echo "✓ uninstall_claude function is defined"
else
  echo "✗ uninstall_claude function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/uninstall_gemini.sh"
if declare -f uninstall_gemini >/dev/null 2>&1; then
  echo "✓ uninstall_gemini function is defined"
else
  echo "✗ uninstall_gemini function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/update_codex.sh"
if declare -f update_codex >/dev/null 2>&1; then
  echo "✓ update_codex function is defined"
else
  echo "✗ update_codex function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/update_claude.sh"
if declare -f update_claude >/dev/null 2>&1; then
  echo "✓ update_claude function is defined"
else
  echo "✗ update_claude function not found"
  exit 1
fi

source "$PROJECT_ROOT/scripts/update_gemini.sh"
if declare -f update_gemini >/dev/null 2>&1; then
  echo "✓ update_gemini function is defined"
else
  echo "✗ update_gemini function not found"
  exit 1
fi
echo ""

# Test 4: Check language files
echo "Test 4: Checking language files..."
if grep -q "MSG_MENU_UNINSTALL" "$PROJECT_ROOT/scripts/i18n/zh_CN.sh"; then
  echo "✓ Chinese uninstall messages added"
else
  echo "✗ Chinese uninstall messages missing"
  exit 1
fi

if grep -q "MSG_MENU_UPDATE" "$PROJECT_ROOT/scripts/i18n/zh_CN.sh"; then
  echo "✓ Chinese update messages added"
else
  echo "✗ Chinese update messages missing"
  exit 1
fi

if grep -q "MSG_MENU_UNINSTALL" "$PROJECT_ROOT/scripts/i18n/en_US.sh"; then
  echo "✓ English uninstall messages added"
else
  echo "✗ English uninstall messages missing"
  exit 1
fi

if grep -q "MSG_MENU_UPDATE" "$PROJECT_ROOT/scripts/i18n/en_US.sh"; then
  echo "✓ English update messages added"
else
  echo "✗ English update messages missing"
  exit 1
fi
echo ""

# Test 5: Check UI functions
echo "Test 5: Checking UI functions..."
if grep -q "print_uninstall_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ print_uninstall_submenu function exists"
else
  echo "✗ print_uninstall_submenu function not found"
  exit 1
fi

if grep -q "print_update_submenu" "$PROJECT_ROOT/scripts/ui.sh"; then
  echo "✓ print_update_submenu function exists"
else
  echo "✗ print_update_submenu function not found"
  exit 1
fi
echo ""

# Test 6: Check main.sh integration
echo "Test 6: Checking main.sh integration..."
if grep -q "uninstall_cli_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ uninstall_cli_submenu function exists"
else
  echo "✗ uninstall_cli_submenu function not found"
  exit 1
fi

if grep -q "update_cli_submenu" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ update_cli_submenu function exists"
else
  echo "✗ update_cli_submenu function not found"
  exit 1
fi

if grep -q "confirm_uninstall" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ confirm_uninstall function exists (二次确认)"
else
  echo "✗ confirm_uninstall function not found"
  exit 1
fi
echo ""

echo "=========================================="
echo "✓ All tests passed!"
echo "=========================================="
echo ""
echo "New features added:"
echo "  - Install CLI tools menu (option 3)"
echo "  - Update CLI tools menu (option 4)"
echo "  - Uninstall CLI tools menu (option 5) with confirmation"
echo ""
echo "Main menu now has 11 options:"
echo "  1. Quick start"
echo "  2. Check environment"
echo "  3. Install CLI tools"
echo "  4. Update CLI tools"
echo "  5. Uninstall CLI tools"
echo "  6. Configure endpoint"
echo "  7. Manual config"
echo "  8. Backup"
echo "  9. Restore"
echo "  10. Switch language"
echo "  11. Exit"
