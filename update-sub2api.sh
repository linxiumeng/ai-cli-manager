#!/usr/bin/env bash
set -euo pipefail

# Sub2API 更新脚本
# 从 GitHub 拉取最新代码并重新编译部署

SSH_KEY="/Users/59108/Documents/codex/服务器管理/腾讯云118.25.138.27/jixiegeming.pem"
SERVER_USER="ubuntu"
SERVER_IP="118.25.138.27"
APP_DIR="/home/ubuntu/apps/sub2api"
SOURCE_DIR="$APP_DIR/source"
BACKUP_DIR="/home/ubuntu/sub2api-backups"

echo "=========================================="
echo "Sub2API 更新脚本"
echo "=========================================="
echo ""

# 在服务器上执行更新
ssh -i "$SSH_KEY" "$SERVER_USER@$SERVER_IP" << 'ENDSSH'
set -euo pipefail

APP_DIR="/home/ubuntu/apps/sub2api"
SOURCE_DIR="$APP_DIR/source"
BACKUP_DIR="/home/ubuntu/sub2api-backups"
GITHUB_REPO="https://github.com/Wei-Shaw/sub2api.git"

echo "步骤 1/7: 备份当前版本..."
BACKUP_NAME="sub2api-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
cp "$APP_DIR/sub2api" "$BACKUP_DIR/$BACKUP_NAME"
echo "✓ 备份完成: $BACKUP_DIR/$BACKUP_NAME"

echo ""
echo "步骤 2/7: 检查源码目录..."
if [ ! -d "$SOURCE_DIR/.git" ]; then
  echo "源码目录不是 git 仓库，重新克隆..."
  rm -rf "$SOURCE_DIR"
  git clone "$GITHUB_REPO" "$SOURCE_DIR"
else
  echo "✓ 源码目录已存在"
fi

echo ""
echo "步骤 3/7: 拉取最新代码..."
cd "$SOURCE_DIR"
git fetch origin
echo "当前分支："
git branch
echo ""
echo "拉取更新..."
git pull origin main || git pull origin master
echo "✓ 代码已更新到最新版本"
echo ""
echo "最新提交："
git log -3 --oneline

echo ""
echo "步骤 4/7: 编译后端..."
cd "$SOURCE_DIR/backend"
make build
echo "✓ 后端编译完成"

echo ""
echo "步骤 5/7: 编译前端..."
cd "$SOURCE_DIR/frontend"
pnpm install
pnpm run build
echo "✓ 前端编译完成"

echo ""
echo "步骤 6/7: 部署新版本..."
# 停止服务
sudo systemctl stop sub2api

# 复制新的二进制文件
cp "$SOURCE_DIR/backend/sub2api" "$APP_DIR/sub2api"
chmod +x "$APP_DIR/sub2api"

# 更新前端资源
if [ -d "$SOURCE_DIR/frontend/dist" ]; then
  rm -rf "$APP_DIR/resources/web"
  mkdir -p "$APP_DIR/resources"
  cp -r "$SOURCE_DIR/frontend/dist" "$APP_DIR/resources/web"
fi

echo "✓ 新版本已部署"

echo ""
echo "步骤 7/7: 启动服务..."
sudo systemctl start sub2api

# 等待服务启动
sleep 3

# 检查服务状态
if sudo systemctl is-active --quiet sub2api; then
  echo "✓ 服务启动成功"
  echo ""
  echo "服务状态："
  sudo systemctl status sub2api --no-pager -l | head -20
else
  echo "✗ 服务启动失败，正在回滚..."
  sudo cp "$BACKUP_DIR/$BACKUP_NAME" "$APP_DIR/sub2api"
  sudo systemctl start sub2api
  echo "已回滚到备份版本"
  exit 1
fi

echo ""
echo "=========================================="
echo "✓ 更新完成！"
echo "=========================================="
echo ""
echo "版本信息："
cd "$SOURCE_DIR"
git log -1 --pretty=format:"提交: %h%nAuthor: %an%nDate: %ad%nMessage: %s%n" --date=format:'%Y-%m-%d %H:%M:%S'
echo ""
echo ""
echo "备份位置: $BACKUP_DIR/$BACKUP_NAME"
echo "访问地址: https://sub2api.leapmotor.work"
ENDSSH

echo ""
echo "🎉 完成！"
