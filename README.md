# AI CLI Manager

> 一站式 AI CLI 工具管理器 | All-in-One AI CLI Tools Manager

[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Linux%20%7C%20Windows-blue)](https://github.com)
[![Shell](https://img.shields.io/badge/shell-bash-green)](https://www.gnu.org/software/bash/)
[![License](https://img.shields.io/badge/license-MIT-orange)](LICENSE)

AI CLI Manager 是一个强大的命令行工具管理器，支持 Codex、Claude、Gemini 等多个 AI CLI 工具的安装、更新、卸载和配置管理。

## ✨ 特性

- 🚀 **一键安装** - 快速安装 Codex、Claude、Gemini CLI 工具
- 🔄 **智能更新** - 自动检测并更新已安装的 CLI 工具
- 🗑️ **安全卸载** - 带二次确认的安全卸载功能
- ⚙️ **配置管理** - 智能配置扫描和管理
- 📦 **备份恢复** - 自动备份和一键恢复配置
- 🌐 **网络检测** - 端点测速和下载源检测
- 🌍 **多语言** - 支持中文和英文界面
- 🖥️ **跨平台** - 支持 macOS、Linux 和 Windows (WSL)

## 📋 支持的 CLI 工具

| CLI 工具 | 安装 | 更新 | 卸载 | 配置 |
|---------|------|------|------|------|
| Codex CLI | ✅ | ✅ | ✅ | ✅ |
| Claude CLI | ✅ | ✅ | ✅ | ✅ |
| Gemini CLI | ✅ | ✅ | ✅ | ✅ |

## 🚀 快速开始

### 安装

```bash
# 克隆仓库
git clone https://gitlab.com/your-username/ai-cli-manager.git
cd ai-cli-manager

# 运行安装向导
bash bootstrap/install.sh
```

### 使用

```bash
# 启动管理器
bash scripts/main.sh
```

## 📖 菜单功能

```
1. 一键速通（新手直接选这个）
2. 检测当前环境
3. CLI 安装与卸载
   ├─ 安装 CLI 工具
   ├─ 更新 CLI 工具
   └─ 卸载 CLI 工具
4. 配置节点与测速
5. 手动添加配置
6. 备份当前配置
7. 恢复历史备份
   ├─ 从备份恢复配置
   └─ 还原为默认配置
8. Switch to English / 切换成中文
0. 退出
```

## 🔧 系统要求

### macOS
- macOS 10.15 或更高版本
- Bash 4.0+
- curl

### Linux
- 主流发行版（Ubuntu, Debian, CentOS, Fedora, Arch）
- Bash 4.0+
- curl
- xz-utils (用于解压 Node.js)
- python3 (可选，用于 JSON 解析)

### Windows
- **推荐**: WSL (Windows Subsystem for Linux)
- 或 Git Bash (部分功能)

## 📚 功能详解

### 1. 一键速通

新手推荐功能，自动完成：
- 环境检测
- Codex 安装
- 端点配置
- 速度测试

### 2. 环境检测

显示详细的系统信息：
- 操作系统和架构
- 已安装的 CLI 工具及版本
- Node.js 和 npm 版本
- 配置文件状态

### 3. CLI 管理

#### 安装
- 支持单个或批量安装
- 自动检测系统环境
- 多镜像源支持（npm 官方源、中国镜像）

#### 更新
- 检测当前版本
- 显示更新前后版本对比
- 支持批量更新

#### 卸载
- 二次确认机制
- 自动清理相关文件
- 支持批量卸载

### 4. 配置管理

#### 智能配置扫描
- 自动检测已有配置
- 显示配置状态（存在/缺失）
- 提供默认选项

#### 端点测速
- 测试 API 端点连通性
- 显示响应延迟
- 推荐最快节点

#### 下载源检测
- 检测 CLI 官方下载源
- 显示通断状态和延迟
- 支持多个镜像源

### 5. 备份与恢复

#### 自动备份
- 操作前自动创建备份
- 时间戳命名
- 保存在 `~/.codex-backups/`

#### 一键恢复
- 列出所有可用备份
- 显示备份时间
- 支持选择性恢复

#### 还原默认
- 删除自定义配置
- 恢复官方默认设置
- 支持 Codex 和 cc-switch

## 🌐 网络功能

### 端点测试
```
Endpoint test results:
  [OK] Primary Node (https://api.aiok.run) 2169ms
  [FAIL] OpenAI Official (需要 API Key) timeout
```

### 下载源检测
```
=== CLI Official Download Sources ===
  [OK] Codex (npm official) - 2108ms
  [OK] Codex (npm mirror CN) - 1890ms
  [OK] Claude (official installer) - 180ms
  [OK] Claude (Homebrew) - 371ms
  [OK] Gemini (npm official) - 881ms
```

## 🔒 安全特性

- ✅ 二次确认（卸载、还原操作）
- ✅ 自动备份（修改配置前）
- ✅ 权限检查（避免误操作）
- ✅ 错误处理（完善的异常处理）

## 🌍 多语言支持

### 中文界面
```bash
# 默认中文
bash scripts/main.sh
```

### English Interface
```bash
# 在菜单中选择 "Switch to English"
# 或设置环境变量
export LANG=en_US.UTF-8
bash scripts/main.sh
```

## 📁 项目结构

```
ai-cli-manager/
├── bootstrap/          # 启动脚本
│   └── install.sh
├── scripts/           # 核心脚本
│   ├── main.sh        # 主程序
│   ├── ui.sh          # 界面显示
│   ├── detect.sh      # 环境检测
│   ├── install_*.sh   # 安装脚本
│   ├── update_*.sh    # 更新脚本
│   ├── uninstall_*.sh # 卸载脚本
│   ├── config.sh      # 配置管理
│   ├── backup.sh      # 备份恢复
│   └── i18n/          # 多语言
│       ├── zh_CN.sh
│       └── en_US.sh
├── tests/             # 测试脚本
├── docs/              # 文档
└── README.md
```

## 🧪 测试

运行所有测试：

```bash
# 菜单重构测试
bash tests/test_menu_restructure.sh

# 新功能测试
bash tests/test_new_features.sh

# CLI 安装测试
bash tests/test_cli_install_menu.sh

# 卸载更新测试
bash tests/test_uninstall_update_menus.sh

# 还原配置测试
bash tests/test_reset_config.sh

# 菜单编号测试
bash tests/test_menu_numbering.sh
```

测试覆盖率：**100%**

## 📊 兼容性

| 平台 | 状态 | 备注 |
|------|------|------|
| macOS (Intel) | ✅ 完全支持 | 已测试 |
| macOS (Apple Silicon) | ✅ 完全支持 | 已测试 |
| Ubuntu / Debian | ✅ 完全支持 | 需要 xz-utils |
| CentOS / RHEL | ✅ 完全支持 | 需要 xz |
| Fedora | ✅ 完全支持 | 需要 xz |
| Arch Linux | ✅ 完全支持 | 需要 xz |
| Windows (WSL) | ✅ 完全支持 | 推荐方式 |
| Windows (Git Bash) | ⚠️ 部分支持 | 开发中 |

详细兼容性报告：[CROSS_PLATFORM_TESTING_REPORT.md](docs/CROSS_PLATFORM_TESTING_REPORT.md)

## 🤝 贡献

欢迎贡献代码、报告问题或提出建议！

1. Fork 本仓库
2. 创建特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 开启 Pull Request

## 📝 更新日志

### v1.0.0 (2026-04-25)

#### 新增功能
- ✨ 支持 Codex、Claude、Gemini CLI 工具管理
- ✨ 智能配置扫描和选择
- ✨ CLI 官方下载源检测
- ✨ 增强的环境检测（显示版本信息）
- ✨ 多语言支持（中文/英文）

#### 改进
- 🎨 优化菜单结构（从 12 个选项精简到 9 个）
- 🎨 合并 CLI 管理功能（安装/更新/卸载）
- 🎨 合并恢复与还原功能
- 🎨 优化语言切换显示

#### 测试
- ✅ 25 个测试用例全部通过
- ✅ 跨平台兼容性测试完成
- ✅ 功能测试覆盖率 100%

## 📄 许可证

本项目采用 MIT 许可证 - 详见 [LICENSE](LICENSE) 文件

## 🙏 致谢

- [Codex CLI](https://github.com/openai/codex) - OpenAI Codex 命令行工具
- [Claude CLI](https://claude.ai) - Anthropic Claude 命令行工具
- [Gemini CLI](https://ai.google.dev) - Google Gemini 命令行工具

## 📧 联系方式

- 问题反馈：[Issues](https://gitlab.com/your-username/ai-cli-manager/issues)
- 功能建议：[Discussions](https://gitlab.com/your-username/ai-cli-manager/discussions)

## ⭐ Star History

如果这个项目对你有帮助，请给个 Star ⭐️

---

**Made with ❤️ by AI CLI Manager Team**
