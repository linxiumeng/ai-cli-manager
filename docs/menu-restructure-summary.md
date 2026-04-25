# 菜单重构总结

## 改进概览

根据用户反馈，对 Codex Configurator 的菜单结构进行了全面优化，从 12 个选项精简到 9 个选项，提升了用户体验。

## 主要改进

### 1. ✅ 合并 CLI 管理功能

**之前**：
- 选项 3：安装 CLI 工具
- 选项 4：更新 CLI 工具
- 选项 5：卸载 CLI 工具

**现在**：
- 选项 3：**CLI 安装与卸载**（三合一）
  - 子菜单 1：安装 CLI 工具
  - 子菜单 2：更新 CLI 工具
  - 子菜单 3：卸载 CLI 工具

### 2. ✅ 合并恢复与还原功能

**之前**：
- 选项 9：恢复历史备份
- 选项 10：删除自定义配置（还原为默认配置）

**现在**：
- 选项 7：**恢复历史备份**（二合一）
  - 子菜单 1：从备份恢复配置
  - 子菜单 2：还原为默认配置

### 3. ✅ 优化语言切换显示

**之前**：
- 中文菜单：切换语言
- 英文菜单：Switch language

**现在**：
- 中文菜单：**Switch to English**（直接显示目标语言）
- 英文菜单：**切换成中文**（直接显示目标语言）

### 4. ✅ 增强环境检测

**之前**：
```
os=Darwin
arch=arm64
shell=/bin/zsh
codex=present
node=present
npm=present
codex_dir=present
ccswitch=present
```

**现在**：
```
=== System Information ===
OS: Darwin
Architecture: arm64
Shell: /bin/zsh

=== Installed CLI Tools ===
Codex: present (codex-cli 0.121.0)
Claude: present (2.1.119 (Claude Code))
Gemini: missing

=== Development Tools ===
Node.js: present (v22.14.0)
npm: present (11.11.0)

=== Configuration ===
Codex config dir: present
cc-switch: present
```

## 新菜单结构（9 个选项）

```
1. 一键速通（新手直接选这个）
2. 检测当前环境 ⭐ 增强
3. CLI 安装与卸载 ⭐ 合并
4. 配置节点与测速
5. 手动添加配置（高级 / cc-switch）
6. 备份当前配置
7. 恢复历史备份 ⭐ 合并
8. Switch to English ⭐ 优化
0. 退出
```

## 子菜单结构

### CLI 安装与卸载（选项 3）
```
=== CLI 安装与卸载菜单 ===
1. 安装 CLI 工具
   ├─ 1. 安装 Codex CLI
   ├─ 2. 安装 Claude CLI
   ├─ 3. 安装 Gemini CLI
   ├─ 4. 安装所有 CLI 工具
   └─ 0. 返回主菜单
2. 更新 CLI 工具
   ├─ 1. 更新 Codex CLI
   ├─ 2. 更新 Claude CLI
   ├─ 3. 更新 Gemini CLI
   ├─ 4. 更新所有 CLI 工具
   └─ 0. 返回主菜单
3. 卸载 CLI 工具
   ├─ 1. 卸载 Codex CLI
   ├─ 2. 卸载 Claude CLI
   ├─ 3. 卸载 Gemini CLI
   ├─ 4. 卸载所有 CLI 工具
   └─ 0. 返回主菜单
0. 返回主菜单
```

### 恢复历史备份（选项 7）
```
=== 恢复与还原菜单 ===
1. 从备份恢复配置
2. 还原为默认配置
   ├─ 1. 还原 Codex 配置
   ├─ 2. 还原 cc-switch 配置
   ├─ 3. 还原所有配置
   └─ 0. 返回主菜单
0. 返回主菜单
```

## 修改的文件

### 核心逻辑
- `scripts/main.sh`
  - 添加 `cli_management_submenu()` 函数
  - 添加 `restore_and_reset_submenu()` 函数
  - 更新主菜单 case 语句

### UI 显示
- `scripts/ui.sh`
  - 更新 `print_main_menu()` - 9 个选项
  - 添加 `print_cli_management_submenu()` 函数
  - 添加 `print_restore_submenu()` 函数

### 环境检测
- `scripts/detect.sh`
  - 增强 `collect_environment_summary()` 函数
  - 添加版本信息显示
  - 优化输出格式

### 多语言
- `scripts/i18n/zh_CN.sh`
  - 更新菜单文本
  - 语言切换显示为 "Switch to English"
  
- `scripts/i18n/en_US.sh`
  - 更新菜单文本
  - 语言切换显示为 "切换成中文"

## 优势

### 1. 更简洁
- 从 12 个选项减少到 9 个选项
- 相关功能归类到一起
- 主菜单更清晰

### 2. 更直观
- 语言切换直接显示目标语言
- 环境检测显示详细版本信息
- 功能分组更合理

### 3. 更易用
- 减少选择困难
- 相关操作集中管理
- 层级结构更清晰

## 待实现功能

根据用户反馈，还有以下功能待实现：

### 1. 测速节点增加 CLI 官方下载通道检测
- [ ] 检测 Codex 官方下载源
- [ ] 检测 Claude 官方下载源
- [ ] 检测 Gemini 官方下载源
- [ ] 显示通断与延迟情况

### 2. 手动添加配置优化
- [ ] 扫描本机已有配置文件
- [ ] 显示可配置的选项
- [ ] 提供默认选项
- [ ] 让用户选择要配置哪个

## 测试

所有测试通过 ✓

运行测试：
```bash
bash tests/test_menu_restructure.sh
```

## 使用

启动配置器：
```bash
bash bootstrap/install.sh
```

或：
```bash
bash scripts/main.sh
```
