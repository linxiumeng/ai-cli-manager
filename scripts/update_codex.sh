#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/install_node.sh"

update_codex() {
  local npm_registry="${NPM_REGISTRY_URL:-https://registry.npmjs.org}"
  local npm_registry_mirror="${NPM_REGISTRY_MIRROR_URL:-https://registry.npmmirror.com}"
  local npm_registry_fallback="${NPM_REGISTRY_FALLBACK_URL:-https://mirrors.cloud.tencent.com/npm}"
  local registry_url=""

  echo "Updating Codex CLI..." >&2

  # Check if codex is installed
  if ! command -v codex >/dev/null 2>&1; then
    echo "Codex CLI is not installed. Please install it first." >&2
    return 1
  fi

  echo "Current version: $(codex --version 2>&1 || echo 'unknown')" >&2

  if ! command -v npm >/dev/null 2>&1; then
    echo "npm is not available" >&2
    return 1
  fi

  if [[ -z "${NPM_CONFIG_PREFIX:-}" ]]; then
    export NPM_CONFIG_PREFIX="$HOME/.local"
  fi

  # Try to update with different registries
  for registry_url in "$npm_registry" "$npm_registry_mirror" "$npm_registry_fallback"; do
    if npm update -g @openai/codex --registry "$registry_url" 2>/dev/null; then
      echo "Codex CLI updated successfully" >&2
      echo "New version: $(codex --version 2>&1 || echo 'unknown')" >&2
      return 0
    fi
  done

  echo "Codex CLI update failed: all npm registries failed" >&2
  return 1
}
