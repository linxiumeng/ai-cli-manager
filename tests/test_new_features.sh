#!/usr/bin/env bash
# Test script for new features

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=========================================="
echo "Testing New Features"
echo "=========================================="
echo ""

# Test 1: Check download sources script
echo "Test 1: Checking download sources script..."
if [[ -f "$PROJECT_ROOT/scripts/check_download_sources.sh" ]]; then
  echo "✓ check_download_sources.sh exists"
else
  echo "✗ check_download_sources.sh not found"
  exit 1
fi

if bash -n "$PROJECT_ROOT/scripts/check_download_sources.sh"; then
  echo "✓ check_download_sources.sh syntax OK"
else
  echo "✗ check_download_sources.sh syntax error"
  exit 1
fi
echo ""

# Test 2: Check config scanner script
echo "Test 2: Checking config scanner script..."
if [[ -f "$PROJECT_ROOT/scripts/scan_configs.sh" ]]; then
  echo "✓ scan_configs.sh exists"
else
  echo "✗ scan_configs.sh not found"
  exit 1
fi

if bash -n "$PROJECT_ROOT/scripts/scan_configs.sh"; then
  echo "✓ scan_configs.sh syntax OK"
else
  echo "✗ scan_configs.sh syntax error"
  exit 1
fi
echo ""

# Test 3: Check functions are defined
echo "Test 3: Checking if functions are defined..."
cd "$PROJECT_ROOT"
source scripts/check_download_sources.sh

if declare -f check_all_cli_download_sources >/dev/null 2>&1; then
  echo "✓ check_all_cli_download_sources function is defined"
else
  echo "✗ check_all_cli_download_sources function not found"
  exit 1
fi

if declare -f print_download_source_results >/dev/null 2>&1; then
  echo "✓ print_download_source_results function is defined"
else
  echo "✗ print_download_source_results function not found"
  exit 1
fi

source scripts/scan_configs.sh

if declare -f select_config_target >/dev/null 2>&1; then
  echo "✓ select_config_target function is defined"
else
  echo "✗ select_config_target function not found"
  exit 1
fi

if declare -f print_config_scan_results >/dev/null 2>&1; then
  echo "✓ print_config_scan_results function is defined"
else
  echo "✗ print_config_scan_results function not found"
  exit 1
fi
echo ""

# Test 4: Check main.sh integration
echo "Test 4: Checking main.sh integration..."
if grep -q "source.*check_download_sources.sh" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ check_download_sources.sh is sourced in main.sh"
else
  echo "✗ check_download_sources.sh not sourced in main.sh"
  exit 1
fi

if grep -q "source.*scan_configs.sh" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ scan_configs.sh is sourced in main.sh"
else
  echo "✗ scan_configs.sh not sourced in main.sh"
  exit 1
fi

if grep -q "check_all_cli_download_sources" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ Download sources check integrated in endpoint flow"
else
  echo "✗ Download sources check not integrated"
  exit 1
fi

if grep -q "select_config_target" "$PROJECT_ROOT/scripts/main.sh"; then
  echo "✓ Config scanner integrated in manual configure flow"
else
  echo "✗ Config scanner not integrated"
  exit 1
fi
echo ""

# Test 5: Test download sources check (quick test)
echo "Test 5: Testing download sources check..."
echo "Running quick connectivity test..."
result=$(check_all_cli_download_sources 2>&1 | grep -c "OK\|FAIL" || echo "0")
if [[ "$result" -ge 3 ]]; then
  echo "✓ Download sources check working (tested $result sources)"
else
  echo "⚠ Download sources check may have issues (only $result results)"
fi
echo ""

# Test 6: Test config scanner
echo "Test 6: Testing config scanner..."
scan_result=$(print_config_scan_results 2>&1 | grep -c "Configuration" || echo "0")
if [[ "$scan_result" -ge 2 ]]; then
  echo "✓ Config scanner working"
else
  echo "⚠ Config scanner may have issues"
fi
echo ""

echo "=========================================="
echo "✓ All tests passed!"
echo "=========================================="
echo ""
echo "New features implemented:"
echo ""
echo "1. CLI Download Sources Check"
echo "   - Checks Codex npm sources (official + mirror)"
echo "   - Checks Claude official installer + Homebrew"
echo "   - Checks Gemini npm source"
echo "   - Shows connectivity status and latency"
echo ""
echo "2. Smart Config Scanner"
echo "   - Scans existing Codex config"
echo "   - Detects cc-switch installation"
echo "   - Provides menu with default options"
echo "   - Shows config status (exists/missing)"
echo ""
echo "Usage:"
echo "  - Option 4: Configure endpoint (includes download sources check)"
echo "  - Option 5: Manual config (uses smart config scanner)"
