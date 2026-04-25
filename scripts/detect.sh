#!/usr/bin/env bash
set -euo pipefail

command_state() {
  local name="$1"

  if command -v "$name" >/dev/null 2>&1; then
    printf '%s\n' "present"
  else
    printf '%s\n' "missing"
  fi
}

codex_dir_state() {
  local codex_dir="${CODEX_HOME:-${HOME}/.codex}"

  if [[ -d "$codex_dir" ]]; then
    printf '%s\n' "present"
  else
    printf '%s\n' "missing"
  fi
}

ccswitch_state() {
  if [[ -d "${HOME}/.cc-switch" ]]; then
    printf '%s\n' "present"
  else
    printf '%s\n' "missing"
  fi
}

collect_environment_summary() {
  local codex_version=""
  local claude_version=""
  local gemini_version=""
  local node_version=""
  local npm_version=""

  # Get versions if installed
  if command -v codex >/dev/null 2>&1; then
    codex_version=$(codex --version 2>&1 | head -1 || echo "unknown")
  fi

  if command -v claude >/dev/null 2>&1; then
    claude_version=$(claude --version 2>&1 | head -1 || echo "unknown")
  fi

  if command -v gemini >/dev/null 2>&1; then
    gemini_version=$(gemini --version 2>&1 | head -1 || echo "unknown")
  fi

  if command -v node >/dev/null 2>&1; then
    node_version=$(node --version 2>&1 || echo "unknown")
  fi

  if command -v npm >/dev/null 2>&1; then
    npm_version=$(npm --version 2>&1 || echo "unknown")
  fi

  cat <<EOF
=== System Information ===
OS: $(uname -s)
Architecture: $(uname -m)
Shell: ${SHELL:-unknown}

=== Installed CLI Tools ===
Codex: $(command_state codex)${codex_version:+ ($codex_version)}
Claude: $(command_state claude)${claude_version:+ ($claude_version)}
Gemini: $(command_state gemini)${gemini_version:+ ($gemini_version)}

=== Development Tools ===
Node.js: $(command_state node)${node_version:+ ($node_version)}
npm: $(command_state npm)${npm_version:+ ($npm_version)}

=== Configuration ===
Codex config dir: $(codex_dir_state)
cc-switch: $(ccswitch_state)
EOF
}
