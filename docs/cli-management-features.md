# CLI 管理功能更新说明

## 新增功能总览

Codex Configurator 现在支持完整的 CLI 工具生命周期管理：

### 1. 安装 CLI 工具（菜单选项 3）
- 安装 Codex CLI
- 安装 Claude CLI
- 安装 Gemini CLI
- 一键安装所有工具

### 2. 更新 CLI 工具（菜单选项 4）
- 更新 Codex CLI
- 更新 Claude CLI
- 更新 Gemini CLI
- 一键更新所有工具

### 3. 卸载 CLI 工具（菜单选项 5）
- 卸载 Codex CLI（带二次确认）
- 卸载 Claude CLI（带二次确认）
- 卸载 Gemini CLI（带二次确认）
- 一键卸载所有工具（带二次确认）

## 新增文件

### 安装脚本
- `scripts/install_claude.sh` - Claude CLI 安装
- `scripts/install_gemini.sh` - Gemini CLI 安装

### 卸载脚本
- `scripts/uninstall_codex.sh` - Codex CLI 卸载
- `scripts/uninstall_claude.sh` - Claude CLI 卸载
- `scripts/uninstall_gemini.sh` - Gemini CLI 卸载

### 更新脚本
- `scripts/update_codex.sh` - Codex CLI 更新
- `scripts/update_claude.sh` - Claude CLI 更新
- `scripts/update_gemini.sh` - Gemini CLI 更新

### 测试脚本
- `tests/test_cli_install_menu.sh` - 安装菜单测试
- `tests/test_uninstall_update_menus.sh` - 卸载和更新菜单测试

### 文档
- `docs/cli-installation-feature.md` - CLI 安装功能说明

## 修改文件

### 核心逻辑
- `scripts/main.sh` - 添加三个子菜单处理函数和二次确认逻辑
- `scripts/ui.sh` - 添加三个子菜单显示函数

### 多语言支持
- `scripts/i18n/zh_CN.sh` - 添加中文菜单文本
- `scripts/i18n/en_US.sh` - 添加英文菜单文本

## 主菜单结构（11 个选项）

```
1. 一键速通（新手直接选这个）
2. 检测当前环境
3. 安装 CLI 工具 ⭐ 新增
4. 更新 CLI 工具 ⭐ 新增
5. 卸载 CLI 工具 ⭐ 新增
6. 配置节点与测速
7. 手动添加配置（高级 / cc-switch）
8. 备份当前配置
9. 恢复历史备份
10. 切换语言
11. 退出
```

## 子菜单结构

### 安装菜单
```
1. 安装 Codex CLI
2. 安装 Claude CLI
3. 安装 Gemini CLI
4. 安装所有 CLI 工具
5. 返回主菜单
```

### 更新菜单
```
1. 更新 Codex CLI
2. 更新 Claude CLI
3. 更新 Gemini CLI
4. 更新所有 CLI 工具
5. 返回主菜单
```

### 卸载菜单（带二次确认）
```
1. 卸载 Codex CLI
2. 卸载 Claude CLI
3. 卸载 Gemini CLI
4. 卸载所有 CLI 工具
5. 返回主菜单
```

## 安全特性

### 二次确认机制
卸载操作会提示用户确认：
```
确认卸载 Codex CLI？此操作不可恢复。[y/N]
```

只有用户输入 `y` 或 `Y` 才会执行卸载操作。

### 版本显示
更新操作会显示当前版本和新版本：
```
Current version: 1.0.0
Updating...
New version: 1.1.0
```

## 安装方式

### Codex CLI
- npm 安装：`@openai/codex`
- 支持多镜像源（官方、npmmirror、腾讯云）

### Claude CLI
- **macOS**: Homebrew (`brew install anthropics/claude/claude`)
- **通用**: 官方脚本 (`curl -fsSL https://claude.ai/install.sh | sh`)
- **备用**: npm (`@anthropic-ai/claude-code`)

### Gemini CLI
- npm 安装：`@google/generative-ai-cli` 或 `gemini-cli`

## 卸载方式

### 自动检测
- 优先使用包管理器卸载（npm、Homebrew）
- 如果包管理器失败，手动清理二进制文件
- 验证卸载是否成功

### 清理位置
- `$NPM_CONFIG_PREFIX/bin/` (默认 `~/.local/bin/`)
- `~/.local/bin/`
- Homebrew 管理的位置

## 更新方式

### 多方式尝试
1. 包管理器更新（Homebrew、npm）
2. 官方安装脚本（Claude）
3. 多镜像源重试（Codex、Gemini）

### 版本对比
更新前后显示版本信息，方便用户确认更新是否成功。

## 测试

运行完整测试：
```bash
bash tests/test_cli_install_menu.sh
bash tests/test_uninstall_update_menus.sh
```

## 使用示例

### 启动配置器
```bash
bash bootstrap/install.sh
```

### 安装 Claude CLI
1. 选择 `3` - 安装 CLI 工具
2. 选择 `2` - 安装 Claude CLI
3. 等待安装完成

### 更新所有工具
1. 选择 `4` - 更新 CLI 工具
2. 选择 `4` - 更新所有 CLI 工具
3. 查看更新结果

### 卸载 Codex CLI
1. 选择 `5` - 卸载 CLI 工具
2. 选择 `1` - 卸载 Codex CLI
3. 输入 `y` 确认卸载
4. 等待卸载完成

## 兼容性

- **macOS**: 完全支持
- **Linux**: 完全支持
- **Windows**: 需要 PowerShell 版本的对应实现

## 注意事项

1. 卸载操作不可恢复，请谨慎操作
2. 更新前会显示当前版本，建议记录
3. 某些操作可能需要管理员权限
4. Gemini CLI 包名可能因官方更新而变化
