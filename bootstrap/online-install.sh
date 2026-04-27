#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/linxiumeng/ai-cli-manager.git}"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.ai-cli-manager}"

echo "=== AI CLI Manager 在线安装 ==="
echo ""

# Check dependencies
if ! command -v git >/dev/null 2>&1; then
  echo "错误: 需要安装 git" >&2
  exit 1
fi

if ! command -v bash >/dev/null 2>&1; then
  echo "错误: 需要 bash" >&2
  exit 1
fi

# Clone or update repository
if [[ -d "$INSTALL_DIR" ]]; then
  echo "检测到已安装，正在更新..."
  cd "$INSTALL_DIR"
  git pull origin main || {
    echo "更新失败，尝试重新克隆..."
    cd ..
    rm -rf "$INSTALL_DIR"
    git clone "$REPO_URL" "$INSTALL_DIR"
  }
else
  echo "正在下载 AI CLI Manager..."
  git clone "$REPO_URL" "$INSTALL_DIR"
fi

cd "$INSTALL_DIR"

# Run the main script
echo ""
echo "启动 AI CLI Manager..."
echo ""

if [[ ! -t 0 ]]; then
  if { exec 3</dev/tty; } 2>/dev/null; then
    bash scripts/main.sh <&3
    exec 3<&-
  else
    bash scripts/main.sh
  fi
else
  bash scripts/main.sh
fi
