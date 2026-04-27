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

format_status() {
  local state="$1"
  local version="$2"
  local can_install="${3:-yes}"

  if [[ "$state" == "present" ]]; then
    printf '\033[32m✓ 已安装\033[0m'
    [[ -n "$version" ]] && printf ' (%s)' "$version"
  else
    if [[ "$can_install" == "yes" ]]; then
      printf '\033[31m✗ 未安装\033[0m \033[90m(本脚本可协助安装)\033[0m'
    else
      printf '\033[33m- 未安装\033[0m'
    fi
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
=== 系统信息 ===
操作系统: $(uname -s)
架构: $(uname -m)
Shell: ${SHELL:-unknown}

=== AI CLI 工具 ===
Codex:  $(format_status "$(command_state codex)" "$codex_version" "yes")
Claude: $(format_status "$(command_state claude)" "$claude_version" "yes")
Gemini: $(format_status "$(command_state gemini)" "$gemini_version" "yes")

=== 开发工具 ===
Node.js: $(format_status "$(command_state node)" "$node_version" "no")
npm:     $(format_status "$(command_state npm)" "$npm_version" "no")

=== 配置目录 ===
Codex 配置: $(format_status "$(codex_dir_state)" "" "no")
cc-switch:  $(format_status "$(ccswitch_state)" "" "no")

EOF
  printf '\n\033[90m按回车键返回主菜单...\033[0m'
  read -r
}
