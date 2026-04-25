#!/usr/bin/env bash
set -euo pipefail

reset_to_default_config() {
  local codex_dir="${CODEX_HOME:-$HOME/.codex}"
  local config_path="$codex_dir/config.toml"
  local auth_path="$codex_dir/auth.json"
  local backup_dir=""
  local confirmation=""

  echo "此操作将删除自定义配置并还原为默认配置" >&2
  echo "将会删除以下文件：" >&2

  if [[ -f "$config_path" ]]; then
    echo "  - $config_path" >&2
  fi

  if [[ -f "$auth_path" ]]; then
    echo "  - $auth_path" >&2
  fi

  if [[ ! -f "$config_path" ]] && [[ ! -f "$auth_path" ]]; then
    echo "未找到自定义配置文件，无需还原" >&2
    return 0
  fi

  echo "" >&2
  printf "确认删除自定义配置并还原为默认配置？此操作不可恢复。[y/N]: " >&2
  read -r confirmation || true

  case "$confirmation" in
    y|Y|yes|YES)
      ;;
    *)
      echo "已取消还原操作" >&2
      return 0
      ;;
  esac

  # Create backup before deletion
  if [[ -f "$config_path" ]] || [[ -f "$auth_path" ]]; then
    backup_dir="$(create_backup "$codex_dir" "before-reset-to-default")"
    echo "已创建备份：$backup_dir" >&2
  fi

  # Delete config files
  if [[ -f "$config_path" ]]; then
    rm -f "$config_path"
    echo "✓ 已删除 config.toml" >&2
  fi

  if [[ -f "$auth_path" ]]; then
    rm -f "$auth_path"
    echo "✓ 已删除 auth.json" >&2
  fi

  echo "" >&2
  echo "配置已还原为默认配置" >&2
  echo "Codex 将使用官方默认设置" >&2

  if [[ -n "${backup_dir:-}" ]]; then
    echo "如需恢复，可以从备份还原：$backup_dir" >&2
  fi

  return 0
}

reset_ccswitch_to_default() {
  local ccswitch_dir="${HOME}/.cc-switch"
  local confirmation=""
  local config_count=0

  if [[ ! -d "$ccswitch_dir" ]]; then
    echo "未检测到 cc-switch，无需还原" >&2
    return 0
  fi

  echo "此操作将删除 cc-switch 的所有自定义配置" >&2
  echo "cc-switch 目录：$ccswitch_dir" >&2

  # Count config directories
  if [[ -d "$ccswitch_dir" ]]; then
    config_count=$(find "$ccswitch_dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
  fi

  if [[ "$config_count" -eq 0 ]]; then
    echo "未找到自定义配置，无需还原" >&2
    return 0
  fi

  echo "找到 $config_count 个自定义配置" >&2
  echo "" >&2
  printf "确认删除 cc-switch 的所有自定义配置？此操作不可恢复。[y/N]: " >&2
  read -r confirmation || true

  case "$confirmation" in
    y|Y|yes|YES)
      ;;
    *)
      echo "已取消还原操作" >&2
      return 0
      ;;
  esac

  # Backup cc-switch directory
  local backup_path="${HOME}/.cc-switch-backup-$(date +%Y%m%d-%H%M%S)"
  cp -r "$ccswitch_dir" "$backup_path"
  echo "已创建备份：$backup_path" >&2

  # Remove all config directories except hidden files
  find "$ccswitch_dir" -mindepth 1 -maxdepth 1 -type d -exec rm -rf {} \; 2>/dev/null || true

  echo "" >&2
  echo "✓ cc-switch 配置已还原为默认" >&2
  echo "如需恢复，可以从备份还原：$backup_path" >&2

  return 0
}
