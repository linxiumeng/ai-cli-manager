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
  cat <<EOF
os=$(uname -s)
arch=$(uname -m)
shell=${SHELL:-unknown}
codex=$(command_state codex)
node=$(command_state node)
npm=$(command_state npm)
codex_dir=$(codex_dir_state)
ccswitch=$(ccswitch_state)
EOF
}
