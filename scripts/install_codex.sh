#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_node.sh"

run_codex_install() {
  if ! has_working_node_toolchain; then
    install_node_user_space
  fi

  if ! has_working_node_toolchain; then
    echo "node/npm are not available after Node.js installation attempt" >&2
    return 1
  fi

  if [[ -z "${NPM_CONFIG_PREFIX:-}" ]]; then
    export NPM_CONFIG_PREFIX="$HOME/.local"
  fi
  mkdir -p "$NPM_CONFIG_PREFIX/bin"
  export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"

  npm install -g @openai/codex
}

ensure_codex_installed() {
  if command -v codex >/dev/null 2>&1 && codex --version >/dev/null 2>&1; then
    return 0
  fi

  run_codex_install
}
