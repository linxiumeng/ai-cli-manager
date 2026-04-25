#!/usr/bin/env bash
set -euo pipefail

# 快速部署脚本
# 使用方法：
#   1. 编辑下面的变量，填写你的服务器信息
#   2. 运行：bash deploy-quick.sh

# ========== 配置区域 ==========
DEPLOY_SERVER_USER="ubuntu"
DEPLOY_SERVER_IP="118.25.138.27"
DEPLOY_SSH_KEY_PATH="/Users/59108/Documents/codex/服务器管理/腾讯云118.25.138.27/jixiegeming.pem"
DEPLOY_TARGET_PATH="/var/www/codex-config"
DEPLOY_DOMAIN="help.aiok.run"
# ==============================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$SCRIPT_DIR/dist/codex-configurator-web"

echo "=========================================="
echo "Codex Configurator 快速部署脚本"
echo "=========================================="
echo ""

# 检查打包产物是否存在
if [[ ! -d "$DIST_DIR" ]]; then
  echo "错误：打包产物不存在，请先运行 bash deploy/publish.sh"
  exit 1
fi

echo "✓ 打包产物已就绪：$DIST_DIR"
echo ""

# 显示配置信息
echo "部署配置："
echo "  服务器：${DEPLOY_SERVER_USER}@${DEPLOY_SERVER_IP}"
echo "  目标路径：${DEPLOY_TARGET_PATH}"
echo "  域名：${DEPLOY_DOMAIN}"
echo ""

# 确认部署
if [[ "${AUTO_CONFIRM:-}" != "yes" ]]; then
  read -p "确认部署？(y/N) " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "已取消部署"
    exit 0
  fi
fi

echo ""
echo "步骤 1/3: 上传文件到服务器临时目录..."
rsync -av --delete \
  -e "ssh -i ${DEPLOY_SSH_KEY_PATH}" \
  "$DIST_DIR/" \
  "${DEPLOY_SERVER_USER}@${DEPLOY_SERVER_IP}:/tmp/codex-configurator-web/"

echo ""
echo "步骤 2/3: 在服务器上部署..."
ssh -i "${DEPLOY_SSH_KEY_PATH}" "${DEPLOY_SERVER_USER}@${DEPLOY_SERVER_IP}" << 'ENDSSH'
set -euo pipefail

DEPLOY_TARGET_PATH="/var/www/codex-config"

echo "  创建目标目录..."
sudo mkdir -p "${DEPLOY_TARGET_PATH}"

echo "  同步文件..."
sudo rsync -av --delete /tmp/codex-configurator-web/ "${DEPLOY_TARGET_PATH}/"

echo "  设置权限..."
sudo chown -R www-data:www-data "${DEPLOY_TARGET_PATH}" 2>/dev/null || sudo chown -R nginx:nginx "${DEPLOY_TARGET_PATH}" 2>/dev/null || true
sudo chmod -R 755 "${DEPLOY_TARGET_PATH}"

echo "  清理临时文件..."
rm -rf /tmp/codex-configurator-web/

echo "✓ 服务器端部署完成"
ENDSSH

echo ""
echo "步骤 3/3: 验证部署..."
echo ""

# 验证文件是否可访问
if curl -fsSL -I "https://${DEPLOY_DOMAIN}/codex-config/install.sh" >/dev/null 2>&1; then
  echo "✓ install.sh 可访问"
else
  echo "✗ install.sh 无法访问"
fi

if curl -fsSL -I "https://${DEPLOY_DOMAIN}/codex-config/assets/codex-configurator.tar.gz" >/dev/null 2>&1; then
  echo "✓ codex-configurator.tar.gz 可访问"
else
  echo "✗ codex-configurator.tar.gz 无法访问"
fi

echo ""
echo "=========================================="
echo "部署完成！"
echo "=========================================="
echo ""
echo "测试安装命令："
echo "  curl -fsSL https://${DEPLOY_DOMAIN}/codex-config/install.sh | bash"
echo ""
echo "或使用自定义 URL："
echo "  CODEX_CONFIG_BASE_URL=https://${DEPLOY_DOMAIN}/codex-config bash <(curl -fsSL https://${DEPLOY_DOMAIN}/codex-config/install.sh)"
echo ""
