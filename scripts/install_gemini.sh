#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_node.sh"

run_gemini_install() {
  local npm_registry="${NPM_REGISTRY_URL:-https://registry.npmjs.org}"
  local npm_registry_mirror="${NPM_REGISTRY_MIRROR_URL:-https://registry.npmmirror.com}"
  local npm_registry_fallback="${NPM_REGISTRY_FALLBACK_URL:-https://mirrors.cloud.tencent.com/npm}"
  local registry_url=""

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

  # Try to install Google Gemini CLI
  for registry_url in "$npm_registry" "$npm_registry_mirror" "$npm_registry_fallback"; do
    printf '⠋ 正在从 %s 安装 Gemini CLI...\r' "$registry_url"
    if retry_with_backoff "install-gemini-package" npm install -g @google/gemini-cli --registry "$registry_url" 2>/dev/null; then
      printf '\033[K✓ Gemini CLI 安装成功\n'
      return 0
    fi
    printf '\033[K'
  done

  echo "Gemini CLI installation failed: all npm registries failed" >&2
  echo "Note: You may need to install it manually from https://ai.google.dev/" >&2
  return 1
}

ensure_gemini_installed() {
  if command -v gemini >/dev/null 2>&1 && gemini --version >/dev/null 2>&1; then
    return 0
  fi

  run_gemini_install
}
