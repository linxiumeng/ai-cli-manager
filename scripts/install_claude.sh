#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_node.sh"

run_claude_install() {
  local install_method=""
  local os_name=""

  os_name="$(uname -s)"

  # Try Homebrew first on macOS
  if [[ "$os_name" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
    echo "Detected Homebrew, attempting to install Claude CLI..." >&2
    if brew tap anthropics/claude 2>/dev/null && brew install claude 2>/dev/null; then
      echo "Claude CLI installed successfully via Homebrew" >&2
      return 0
    fi
  fi

  # Try official installer script
  echo "Attempting to install Claude CLI via official installer..." >&2
  if curl -fsSL https://claude.ai/install.sh | sh; then
    echo "Claude CLI installed successfully via official installer" >&2
    return 0
  fi

  # Fallback to npm if Node.js is available
  if has_working_node_toolchain; then
    echo "Attempting to install Claude CLI via npm..." >&2

    if [[ -z "${NPM_CONFIG_PREFIX:-}" ]]; then
      export NPM_CONFIG_PREFIX="$HOME/.local"
    fi
    mkdir -p "$NPM_CONFIG_PREFIX/bin"
    export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"

    local npm_registry="${NPM_REGISTRY_URL:-https://registry.npmjs.org}"

    if npm install -g @anthropic-ai/claude-code --registry "$npm_registry" 2>/dev/null; then
      echo "Claude CLI installed successfully via npm" >&2
      return 0
    fi
  fi

  echo "Claude CLI installation failed: all methods failed" >&2
  return 1
}

ensure_claude_installed() {
  if command -v claude >/dev/null 2>&1 && claude --version >/dev/null 2>&1; then
    return 0
  fi

  run_claude_install
}
