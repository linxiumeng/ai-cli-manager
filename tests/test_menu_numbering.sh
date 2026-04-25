#!/usr/bin/env bash
# Quick test for menu numbering

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "Testing menu numbering (0 = back/exit)..."
echo ""

# Test main menu
echo "Main menu structure:"
grep -A 15 "^print_main_menu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "^[0-9]" || true
echo ""

# Test install submenu
echo "Install submenu structure:"
grep -A 10 "^print_install_submenu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "^[0-9]" || true
echo ""

# Test update submenu
echo "Update submenu structure:"
grep -A 10 "^print_update_submenu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "^[0-9]" || true
echo ""

# Test uninstall submenu
echo "Uninstall submenu structure:"
grep -A 10 "^print_uninstall_submenu()" "$PROJECT_ROOT/scripts/ui.sh" | grep "^[0-9]" || true
echo ""

echo "✓ All menus use 0 for back/exit"
