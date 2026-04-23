#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${CODEX_CONFIG_BASE_URL:-https://dev.leapmotor.work/codex-configurator}"
INSTALL_ROOT="${CODEX_CONFIG_INSTALL_ROOT:-$HOME/.codex-configurator-installer/Codex Configurator}"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/codex-configurator-bootstrap.XXXXXX")"
ARCHIVE_PATH="$TMP_DIR/codex-configurator.tar.gz"
EXTRACT_ROOT="$TMP_DIR/extracted"

cleanup() {
  rm -rf "$TMP_DIR"
}

main() {
  trap cleanup EXIT

  if ! command -v curl >/dev/null 2>&1; then
    printf 'curl is required for the remote installer.\n' >&2
    exit 1
  fi

  if ! command -v tar >/dev/null 2>&1; then
    printf 'tar is required for the remote installer.\n' >&2
    exit 1
  fi

  mkdir -p "$EXTRACT_ROOT" "$(dirname "$INSTALL_ROOT")"

  printf 'Bootstrap ready\n'
  printf 'Package source: %s/assets/codex-configurator.tar.gz\n' "$BASE_URL"

  curl -fsSL "${BASE_URL%/}/assets/codex-configurator.tar.gz" -o "$ARCHIVE_PATH"
  tar -xzf "$ARCHIVE_PATH" -C "$EXTRACT_ROOT"

  rm -rf "$INSTALL_ROOT"
  mv "$EXTRACT_ROOT/Codex Configurator" "$INSTALL_ROOT"

  if [[ ! -t 0 ]]; then
    if { exec 3</dev/tty; } 2>/dev/null; then
      bash "$INSTALL_ROOT/bootstrap/install.sh" "$@" <&3
      exec 3<&-
    else
      bash "$INSTALL_ROOT/bootstrap/install.sh" "$@"
    fi
  else
    bash "$INSTALL_ROOT/bootstrap/install.sh" "$@"
  fi
}

main "$@"
