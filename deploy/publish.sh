#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_ROOT="$PROJECT_ROOT/dist/codex-configurator-web"
PACKAGE_ROOT="$DIST_ROOT/package"
ASSETS_ROOT="$DIST_ROOT/assets"
PACKAGE_NAME="Codex Configurator"

require_command() {
  local command_name="$1"
  if ! command -v "$command_name" >/dev/null 2>&1; then
    printf 'Missing required command: %s\n' "$command_name" >&2
    exit 1
  fi
}

copy_into_package() {
  local source_path="$1"
  local target_path="$PACKAGE_ROOT/$PACKAGE_NAME/$2"

  mkdir -p "$(dirname "$target_path")"
  cp -R "$source_path" "$target_path"
}

main() {
  local version=""
  local build_time=""

  require_command tar
  require_command zip
  require_command python3

  version="$(git -C "$PROJECT_ROOT" rev-parse --short HEAD 2>/dev/null || printf 'local')"
  build_time="$(date '+%Y-%m-%d %H:%M:%S %Z')"

  rm -rf "$DIST_ROOT"
  mkdir -p "$PACKAGE_ROOT/$PACKAGE_NAME" "$ASSETS_ROOT"

  copy_into_package "$PROJECT_ROOT/bootstrap" "bootstrap"
  copy_into_package "$PROJECT_ROOT/scripts" "scripts"
  copy_into_package "$PROJECT_ROOT/powershell" "powershell"
  copy_into_package "$PROJECT_ROOT/README.md" "README.md"
  copy_into_package "$PROJECT_ROOT/docs" "docs"

  find "$PACKAGE_ROOT/$PACKAGE_NAME" \
    \( -name '.DS_Store' -o -name '.keep' \) \
    -delete
  rm -rf "$PACKAGE_ROOT/$PACKAGE_NAME/docs/superpowers"

  cp "$PROJECT_ROOT/deploy/site/index.html" "$DIST_ROOT/index.html"
  cp "$PROJECT_ROOT/deploy/remote/install.sh" "$DIST_ROOT/install.sh"
  cp "$PROJECT_ROOT/deploy/remote/install.ps1" "$DIST_ROOT/install.ps1"
  cp "$PROJECT_ROOT/deploy/nginx-codex-configurator.conf.sample" "$DIST_ROOT/nginx-codex-configurator.conf.sample"

  chmod +x "$DIST_ROOT/install.sh"

  printf '%s\n' "$version" > "$DIST_ROOT/VERSION"
  printf '%s\n' "$build_time" > "$DIST_ROOT/BUILD_TIME"

  (
    cd "$PACKAGE_ROOT"
    tar -czf "$ASSETS_ROOT/codex-configurator.tar.gz" "$PACKAGE_NAME"
    zip -qr "$ASSETS_ROOT/codex-configurator.zip" "$PACKAGE_NAME"
  )

  python3 - "$DIST_ROOT" <<'PY'
import hashlib
import pathlib
import sys

dist_root = pathlib.Path(sys.argv[1])
assets_root = dist_root / "assets"
lines = []

for path in sorted(assets_root.iterdir()):
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    lines.append(f"{digest}  {path.name}")

(dist_root / "SHA256SUMS").write_text("\n".join(lines) + "\n", encoding="utf-8")
PY

  printf 'Publish bundle created at %s\n' "$DIST_ROOT"
}

main "$@"
