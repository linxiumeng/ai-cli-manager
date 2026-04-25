#!/usr/bin/env bash
set -euo pipefail

uninstall_codex() {
  local npm_prefix="${NPM_CONFIG_PREFIX:-$HOME/.local}"

  echo "Uninstalling Codex CLI..." >&2

  # Check if codex is installed
  if ! command -v codex >/dev/null 2>&1; then
    echo "Codex CLI is not installed" >&2
    return 1
  fi

  # Try npm uninstall
  if command -v npm >/dev/null 2>&1; then
    if npm uninstall -g @openai/codex 2>/dev/null; then
      echo "Codex CLI uninstalled successfully via npm" >&2
      return 0
    fi
  fi

  # Manual cleanup if npm fails
  if [[ -f "$npm_prefix/bin/codex" ]]; then
    rm -f "$npm_prefix/bin/codex"
    echo "Codex CLI binary removed from $npm_prefix/bin" >&2
  fi

  # Check if still exists
  if command -v codex >/dev/null 2>&1; then
    echo "Warning: Codex CLI may still be installed in another location" >&2
    echo "Found at: $(which codex)" >&2
    return 1
  fi

  echo "Codex CLI uninstalled successfully" >&2
  return 0
}
