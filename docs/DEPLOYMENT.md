# 部署指南

## 方案 1：从 Git 仓库直接安装（推荐）

### 1. 上传代码到 Git 仓库

```bash
# 如果还没有推送到远程仓库
git remote add origin https://gitlab.com/your-username/ai-cli-manager.git
git push -u origin main
```

### 2. 修改安装脚本中的仓库地址

编辑 `bootstrap/online-install.sh`，修改第 4 行：

```bash
REPO_URL="${REPO_URL:-https://gitlab.com/your-username/ai-cli-manager.git}"
```

改为你的实际仓库地址。

### 3. 部署到服务器

将 `bootstrap/online-install.sh` 上传到你的 Web 服务器：

```bash
# 例如上传到 Nginx 静态目录
scp bootstrap/online-install.sh user@your-server:/var/www/html/tools/ai-cli-manager/install.sh
```

### 4. 用户使用

用户只需执行：

```bash
curl -fsSL https://help.aiok.run/tools/ai-cli-manager/install.sh | bash
```

或者指定自定义安装目录：

```bash
curl -fsSL https://help.aiok.run/tools/ai-cli-manager/install.sh | INSTALL_DIR=/opt/ai-cli bash
```

---

## 方案 2：打包静态文件到服务器

### 1. 创建发布包

```bash
# 在项目根目录执行
tar -czf ai-cli-manager.tar.gz \
  --exclude='.git' \
  --exclude='.DS_Store' \
  --exclude='*.xcodeproj' \
  --exclude='CodexMac*' \
  --exclude='dist' \
  scripts/ \
  bootstrap/ \
  docs/ \
  tests/ \
  README.md \
  LICENSE
```

### 2. 创建服务器端安装脚本

创建 `server-install.sh`：

```bash
#!/usr/bin/env bash
set -euo pipefail

DOWNLOAD_URL="https://help.aiok.run/tools/ai-cli-manager/ai-cli-manager.tar.gz"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.ai-cli-manager}"

echo "=== AI CLI Manager 在线安装 ==="

# Download and extract
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

echo "正在下载..."
curl -fsSL "$DOWNLOAD_URL" | tar -xz

echo "启动 AI CLI Manager..."
bash scripts/main.sh
```

### 3. 上传到服务器

```bash
# 上传压缩包和安装脚本
scp ai-cli-manager.tar.gz user@your-server:/var/www/html/tools/ai-cli-manager/
scp server-install.sh user@your-server:/var/www/html/tools/ai-cli-manager/install.sh
```

### 4. 用户使用

```bash
curl -fsSL https://help.aiok.run/tools/ai-cli-manager/install.sh | bash
```

---

## 方案 3：使用 GitHub/GitLab Pages

### 1. 启用 Pages

在 GitLab/GitHub 仓库设置中启用 Pages 功能。

### 2. 创建 `.gitlab-ci.yml` 或 GitHub Actions

GitLab CI 示例：

```yaml
pages:
  stage: deploy
  script:
    - mkdir -p public
    - cp bootstrap/online-install.sh public/install.sh
    - chmod +x public/install.sh
  artifacts:
    paths:
      - public
  only:
    - main
```

### 3. 用户使用

```bash
curl -fsSL https://your-username.gitlab.io/ai-cli-manager/install.sh | bash
```

---

## 更新部署

### 自动更新

脚本会自动检测已安装版本并更新：

```bash
# 用户再次执行安装命令即可更新
curl -fsSL https://help.aiok.run/tools/ai-cli-manager/install.sh | bash
```

### 手动更新

```bash
cd ~/.ai-cli-manager
git pull origin main
bash scripts/main.sh
```

---

## 环境变量

用户可以通过环境变量自定义安装：

```bash
# 自定义仓库地址
REPO_URL=https://your-custom-repo.git curl -fsSL ... | bash

# 自定义安装目录
INSTALL_DIR=/opt/ai-cli curl -fsSL ... | bash

# 组合使用
REPO_URL=https://... INSTALL_DIR=/opt/ai-cli curl -fsSL ... | bash
```

---

## 验证部署

测试安装脚本是否可访问：

```bash
curl -I https://help.aiok.run/tools/ai-cli-manager/install.sh
```

应该返回 `200 OK`。
