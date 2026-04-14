#!/usr/bin/env bash
set -euo pipefail

timestamp_utc() {
  date -u +"%Y%m%dT%H%M%SZ"
}

create_backup() {
  local codex_dir="$1"
  local reason="$2"
  local backup_root="${3:-${HOME}/.codex-configurator/backups}"
  local backup_dir=""

  mkdir -p "$backup_root"
  backup_dir="$(mktemp -d "$backup_root/$(timestamp_utc)-XXXXXX")"

  if [[ -f "$codex_dir/config.toml" ]]; then
    cp "$codex_dir/config.toml" "$backup_dir/config.toml"
  fi

  if [[ -f "$codex_dir/auth.json" ]]; then
    cp "$codex_dir/auth.json" "$backup_dir/auth.json"
  fi

  printf '{\n  "reason": "%s"\n}\n' "$reason" > "$backup_dir/backup.json"
  printf '%s\n' "$backup_dir"
}

list_backups() {
  local backup_root="${1:-${HOME}/.codex-configurator/backups}"

  if [[ ! -d "$backup_root" ]]; then
    return 0
  fi

  find "$backup_root" -mindepth 1 -maxdepth 1 -type d | sort -r
}
