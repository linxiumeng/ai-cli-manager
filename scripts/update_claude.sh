#!/usr/bin/env bash
set -euo pipefail

update_claude() {
  local os_name=""

  echo "Updating Claude CLI..." >&2

  # Check if claude is installed
  if ! command -v claude >/dev/null 2>&1; then
    echo "Claude CLI is not installed. Please install it first." >&2
    return 1
  fi

  echo "Current version: $(claude --version 2>&1 || echo 'unknown')" >&2

  os_name="$(uname -s)"

  # Try Homebrew first on macOS
  if [[ "$os_name" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
    if brew list claude >/dev/null 2>&1; then
      echo "Updating Claude CLI via Homebrew..." >&2
      if brew upgrade claude 2>/dev/null; then
        echo "Claude CLI updated successfully via Homebrew" >&2
        echo "New version: $(claude --version 2>&1 || echo 'unknown')" >&2
        return 0
      fi
    fi
  fi

  # Try official update method
  echo "Attempting to update Claude CLI via official installer..." >&2
  if curl -fsSL https://claude.ai/install.sh | sh; then
    echo "Claude CLI updated successfully" >&2
    echo "New version: $(claude --version 2>&1 || echo 'unknown')" >&2
    return 0
  fi

  # Try npm update
  if command -v npm >/dev/null 2>&1; then
    echo "Attempting to update Claude CLI via npm..." >&2
    if npm update -g @anthropic-ai/claude-code 2>/dev/null; then
      echo "Claude CLI updated successfully via npm" >&2
      echo "New version: $(claude --version 2>&1 || echo 'unknown')" >&2
      return 0
    fi
  fi

  echo "Claude CLI update failed: all methods failed" >&2
  return 1
}
