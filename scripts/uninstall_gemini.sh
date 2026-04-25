#!/usr/bin/env bash
set -euo pipefail

uninstall_gemini() {
  local npm_prefix="${NPM_CONFIG_PREFIX:-$HOME/.local}"

  echo "Uninstalling Gemini CLI..." >&2

  # Check if gemini is installed
  if ! command -v gemini >/dev/null 2>&1; then
    echo "Gemini CLI is not installed" >&2
    return 1
  fi

  # Try npm uninstall with different package names
  if command -v npm >/dev/null 2>&1; then
    if npm uninstall -g @google/generative-ai-cli 2>/dev/null; then
      echo "Gemini CLI uninstalled successfully via npm" >&2
      return 0
    fi

    if npm uninstall -g gemini-cli 2>/dev/null; then
      echo "Gemini CLI uninstalled successfully via npm" >&2
      return 0
    fi
  fi

  # Manual cleanup
  if [[ -f "$npm_prefix/bin/gemini" ]]; then
    rm -f "$npm_prefix/bin/gemini"
    echo "Gemini CLI binary removed from $npm_prefix/bin" >&2
  fi

  # Check if still exists
  if command -v gemini >/dev/null 2>&1; then
    echo "Warning: Gemini CLI may still be installed in another location" >&2
    echo "Found at: $(which gemini)" >&2
    return 1
  fi

  echo "Gemini CLI uninstalled successfully" >&2
  return 0
}
