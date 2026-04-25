# CLI 安装功能说明

## 新增功能

Codex Configurator 现在支持安装多个 AI CLI 工具：

- **Codex CLI** - OpenAI Codex 命令行工具
- **Claude CLI** - Anthropic Claude 命令行工具  
- **Gemini CLI** - Google Gemini 命令行工具

## 使用方法

运行配置器后，选择菜单选项 `3. 安装 CLI 工具`，会进入子菜单：

```
=== CLI 安装菜单 ===
1. 安装 Codex CLI
2. 安装 Claude CLI
3. 安装 Gemini CLI
4. 安装所有 CLI 工具
5. 返回主菜单
```

## 安装方式

### Codex CLI
- 通过 npm 安装：`npm install -g @openai/codex`
- 支持多个 npm 镜像源（官方源、npmmirror、腾讯云镜像）

### Claude CLI
- **macOS**: 优先尝试 Homebrew (`brew install anthropics/claude/claude`)
- **所有平台**: 官方安装脚本 (`curl -fsSL https://claude.ai/install.sh | sh`)
- **备用方案**: npm 安装 (`npm install -g @anthropic-ai/claude-code`)

### Gemini CLI
- 通过 npm 安装：`npm install -g @google/generative-ai-cli` 或 `gemini-cli`
- 如果包不存在，会提示用户手动安装

## 技术实现

### 新增文件

1. **scripts/install_claude.sh** - Claude CLI 安装脚本
2. **scripts/install_gemini.sh** - Gemini CLI 安装脚本
3. **tests/test_cli_install_menu.sh** - 功能测试脚本

### 修改文件

1. **scripts/main.sh**
   - 添加 `install_cli_submenu()` 函数处理子菜单
   - 引入新的安装脚本
   - 修改菜单选项 3 的处理逻辑

2. **scripts/ui.sh**
   - 添加 `print_install_submenu()` 函数显示子菜单

3. **scripts/i18n/zh_CN.sh** 和 **scripts/i18n/en_US.sh**
   - 添加子菜单相关的多语言文本

## 测试

运行测试脚本验证功能：

```bash
bash tests/test_cli_install_menu.sh
```

## 注意事项

1. **Node.js 依赖**: Codex 和 Gemini CLI 需要 Node.js 环境，脚本会自动检测并安装
2. **Claude CLI**: 优先使用官方安装方式，确保获取最新版本
3. **Gemini CLI**: 包名可能因 Google 官方更新而变化，如安装失败请参考官方文档
4. **权限要求**: 某些安装方式可能需要 sudo 权限（如 Homebrew）

## 兼容性

- **macOS**: 完全支持，Claude CLI 可通过 Homebrew 安装
- **Linux**: 完全支持，通过官方脚本或 npm 安装
- **Windows**: 支持通过 npm 安装（需要 PowerShell 版本的对应实现）
