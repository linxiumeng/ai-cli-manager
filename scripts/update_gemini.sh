#!/usr/bin/env bash
set -euo pipefail

update_gemini() {
  local npm_registry="${NPM_REGISTRY_URL:-https://registry.npmjs.org}"

  echo "Updating Gemini CLI..." >&2

  # Check if gemini is installed
  if ! command -v gemini >/dev/null 2>&1; then
    echo "Gemini CLI is not installed. Please install it first." >&2
    return 1
  fi

  echo "Current version: $(gemini --version 2>&1 || echo 'unknown')" >&2

  if ! command -v npm >/dev/null 2>&1; then
    echo "npm is not available" >&2
    return 1
  fi

  # Try to update with different package names
  if npm update -g @google/generative-ai-cli --registry "$npm_registry" 2>/dev/null; then
    echo "Gemini CLI updated successfully" >&2
    echo "New version: $(gemini --version 2>&1 || echo 'unknown')" >&2
    return 0
  fi

  if npm update -g gemini-cli --registry "$npm_registry" 2>/dev/null; then
    echo "Gemini CLI updated successfully" >&2
    echo "New version: $(gemini --version 2>&1 || echo 'unknown')" >&2
    return 0
  fi

  echo "Gemini CLI update failed" >&2
  return 1
}
