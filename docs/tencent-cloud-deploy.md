# Tencent Cloud Deployment Guide

本指南用于把当前项目发布到生产环境。

**⚠️ 安全提示**: 请勿在文档中硬编码敏感信息。使用环境变量或配置文件管理部署凭证。

## 环境配置

复制 `.env.example` 到 `.env` 并填写实际值：

```bash
cp .env.example .env
# 编辑 .env 文件，填写实际的服务器信息
```

## 发布形态

- 静态引导页：`/codex-configurator/`
- 远程 Unix 安装脚本：`/codex-configurator/install.sh`
- 远程 Windows 安装脚本：`/codex-configurator/install.ps1`
- 完整发布包：
  - `/codex-configurator/assets/codex-configurator.tar.gz`
  - `/codex-configurator/assets/codex-configurator.zip`

## 1. 本地打包

```bash
cd "Codex Configurator"
bash deploy/publish.sh
```

打包产物目录：

- `dist/codex-configurator-web/`

## 2. 上传到服务器

使用环境变量配置部署信息：

```bash
# 加载环境变量
source .env

# 上传到服务器
rsync -av --delete \
  -e "ssh -i ${DEPLOY_SSH_KEY_PATH}" \
  dist/codex-configurator-web/ \
  ${DEPLOY_SERVER_USER}@${DEPLOY_SERVER_IP}:/tmp/codex-configurator-web/
```

```bash
# 登录服务器
ssh -i ${DEPLOY_SSH_KEY_PATH} ${DEPLOY_SERVER_USER}@${DEPLOY_SERVER_IP}

# 部署到目标目录
sudo mkdir -p ${DEPLOY_TARGET_PATH}
sudo rsync -av --delete /tmp/codex-configurator-web/ ${DEPLOY_TARGET_PATH}/
sudo chown -R www-data:www-data ${DEPLOY_TARGET_PATH}
```

## 3. 配置 Nginx

把 `deploy/nginx-codex-configurator.conf.sample` 中的 `location` 段加入 Nginx 配置文件。

推荐放在现有 `/ai_api/` 之后、`/api/` 之前。

然后执行：

```bash
sudo nginx -t
sudo systemctl reload nginx
```

## 4. 验证

服务器本机：

```bash
curl -I http://127.0.0.1
curl -k -I https://${DEPLOY_DOMAIN}/codex-configurator/
curl -k -I https://${DEPLOY_DOMAIN}/codex-configurator/install.sh
curl -k -I https://${DEPLOY_DOMAIN}/codex-configurator/assets/codex-configurator.tar.gz
```

公网验证：

```bash
curl -I https://${DEPLOY_DOMAIN}/codex-configurator/
curl -I https://${DEPLOY_DOMAIN}/codex-configurator/install.sh
curl -I https://${DEPLOY_DOMAIN}/codex-configurator/install.ps1
```

Unix 一键安装链路验证：

```bash
curl -fsSL https://${DEPLOY_DOMAIN}/codex-configurator/install.sh | bash
```

Windows 一键安装链路验证：

```powershell
powershell -ExecutionPolicy Bypass -Command "irm https://${DEPLOY_DOMAIN}/codex-configurator/install.ps1 | iex"
```

## 5. 回滚

如果只是页面或安装包出问题，回滚方式最简单：

1. 把上一版 `dist/codex-configurator-web/` 重新 rsync 到服务器
2. 如果是 Nginx 配置出问题，先恢复 Nginx 配置文件的备份
3. 执行 `sudo nginx -t && sudo systemctl reload nginx`

## 6. 交付要求

每次发布后，记得同步更新部署记录和文档。

## 安全注意事项

- 不要在代码仓库中提交 `.env` 文件
- 定期轮换 SSH 密钥
- 使用最小权限原则配置服务器访问
- 定期审计部署日志
