#!/usr/bin/env bash
set -euo pipefail

echo "=== AI CLI Manager 一键安装 ==="
echo ""

# 检查依赖
if ! command -v git &> /dev/null; then
    echo "错误: 未找到 git，请先安装 git"
    exit 1
fi

if ! command -v bash &> /dev/null; then
    echo "错误: 未找到 bash"
    exit 1
fi

# 设置安装目录
INSTALL_DIR="${HOME}/.ai-cli-manager"

# 如果已存在，询问是否覆盖
if [[ -d "$INSTALL_DIR" ]]; then
    echo "检测到已安装的 AI CLI Manager: $INSTALL_DIR"
    read -p "是否重新安装？(y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "取消安装"
        exit 0
    fi
    rm -rf "$INSTALL_DIR"
fi

# 克隆仓库
echo "正在下载 AI CLI Manager..."
if ! git clone --depth 1 https://gitlab.com/your-username/ai-cli-manager.git "$INSTALL_DIR" 2>/dev/null; then
    echo "错误: 克隆仓库失败，请检查网络连接"
    exit 1
fi

echo "下载完成！"
echo ""

# 启动管理器
echo "正在启动 AI CLI Manager..."
cd "$INSTALL_DIR"
bash scripts/main.sh
