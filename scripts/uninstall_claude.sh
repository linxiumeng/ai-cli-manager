#!/usr/bin/env bash
set -euo pipefail

uninstall_claude() {
  local os_name=""
  local npm_prefix="${NPM_CONFIG_PREFIX:-$HOME/.local}"

  echo "Uninstalling Claude CLI..." >&2

  # Check if claude is installed
  if ! command -v claude >/dev/null 2>&1; then
    echo "Claude CLI is not installed" >&2
    return 1
  fi

  os_name="$(uname -s)"

  # Try Homebrew first on macOS
  if [[ "$os_name" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
    if brew list claude >/dev/null 2>&1; then
      echo "Uninstalling Claude CLI via Homebrew..." >&2
      if brew uninstall claude 2>/dev/null; then
        echo "Claude CLI uninstalled successfully via Homebrew" >&2
        return 0
      fi
    fi
  fi

  # Try npm uninstall
  if command -v npm >/dev/null 2>&1; then
    if npm uninstall -g @anthropic-ai/claude-code 2>/dev/null; then
      echo "Claude CLI uninstalled successfully via npm" >&2
      return 0
    fi
  fi

  # Manual cleanup
  if [[ -f "$npm_prefix/bin/claude" ]]; then
    rm -f "$npm_prefix/bin/claude"
    echo "Claude CLI binary removed from $npm_prefix/bin" >&2
  fi

  if [[ -f "$HOME/.local/bin/claude" ]]; then
    rm -f "$HOME/.local/bin/claude"
    echo "Claude CLI binary removed from ~/.local/bin" >&2
  fi

  # Check if still exists
  if command -v claude >/dev/null 2>&1; then
    echo "Warning: Claude CLI may still be installed in another location" >&2
    echo "Found at: $(which claude)" >&2
    return 1
  fi

  echo "Claude CLI uninstalled successfully" >&2
  return 0
}
