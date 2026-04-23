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

format_backup_timestamp() {
  local backup_dir="$1"
  local backup_name=""
  local raw_ts=""

  backup_name="$(basename "$backup_dir")"
  raw_ts="${backup_name%%-*}"

  if [[ "$raw_ts" =~ ^([0-9]{4})([0-9]{2})([0-9]{2})T([0-9]{2})([0-9]{2})([0-9]{2})Z$ ]]; then
    printf '%s-%s-%s %s:%s:%s UTC\n' \
      "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" \
      "${BASH_REMATCH[4]}" "${BASH_REMATCH[5]}" "${BASH_REMATCH[6]}"
    return 0
  fi

  printf 'unknown date\n'
}
