#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/backup.sh"

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT
mkdir -p "$workspace/.codex"
printf 'model = "gpt-5.4"\n' > "$workspace/.codex/config.toml"
printf '{"apiKey":"sk-test"}\n' > "$workspace/.codex/auth.json"

backup_dir="$(create_backup "$workspace/.codex" "before-write" "$workspace/backups")"
[[ -f "$backup_dir/config.toml" ]] || fail "config backup should exist"
[[ -f "$backup_dir/auth.json" ]] || fail "auth backup should exist"

backup_dir_2="$(create_backup "$workspace/.codex" "before-write" "$workspace/backups")"
[[ -d "$backup_dir_2" ]] || fail "second backup directory should exist"
[[ "$backup_dir" != "$backup_dir_2" ]] || fail "backups created in quick succession should have unique directories"
