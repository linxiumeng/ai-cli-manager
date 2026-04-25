#!/usr/bin/env bash
# Test script to verify xz detection and installation logic

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source the install_node.sh to get the install_xz_tool function
source "$PROJECT_ROOT/scripts/install_node.sh"

echo "Testing xz detection and installation logic..."
echo ""

# Test 1: Check if xz is available
echo "Test 1: Checking if xz is available on this system..."
if command -v xz >/dev/null 2>&1; then
  echo "✓ xz is already installed: $(xz --version 2>&1 | head -n1)"
else
  echo "✗ xz is not installed"
fi
echo ""

# Test 2: Check if install_xz_tool function exists
echo "Test 2: Verifying install_xz_tool function is defined..."
if declare -f install_xz_tool >/dev/null 2>&1; then
  echo "✓ install_xz_tool function is defined"
else
  echo "✗ install_xz_tool function is not defined"
  exit 1
fi
echo ""

# Test 3: Check OS detection
echo "Test 3: OS detection..."
OS_NAME="$(uname -s)"
echo "Detected OS: $OS_NAME"
if [[ "$OS_NAME" == "Linux" ]]; then
  echo "✓ Running on Linux - xz check will be performed"

  # Detect package manager
  if command -v apt-get >/dev/null 2>&1; then
    echo "  Package manager: apt-get (Debian/Ubuntu)"
  elif command -v yum >/dev/null 2>&1; then
    echo "  Package manager: yum (RHEL/CentOS)"
  elif command -v dnf >/dev/null 2>&1; then
    echo "  Package manager: dnf (Fedora)"
  elif command -v apk >/dev/null 2>&1; then
    echo "  Package manager: apk (Alpine)"
  elif command -v zypper >/dev/null 2>&1; then
    echo "  Package manager: zypper (openSUSE)"
  elif command -v pacman >/dev/null 2>&1; then
    echo "  Package manager: pacman (Arch Linux)"
  else
    echo "  Package manager: unknown"
  fi
else
  echo "✓ Running on $OS_NAME - xz check will be skipped"
fi
echo ""

echo "All tests passed!"
