#!/usr/bin/env bash
set -euo pipefail

detect_node_archive() {
  local node_version="${1:-${NODE_VERSION:-22.15.0}}"
  local os_name="${2:-$(uname -s)}"
  local arch_name="${3:-$(uname -m)}"
  local platform=""
  local node_arch=""
  local extension=""

  case "$os_name" in
    Darwin)
      platform="darwin"
      extension="tar.gz"
      ;;
    Linux)
      platform="linux"
      extension="tar.xz"
      ;;
    *)
      echo "Unsupported operating system for Node.js install: $os_name" >&2
      return 1
      ;;
  esac

  case "$arch_name" in
    x86_64|amd64)
      node_arch="x64"
      ;;
    arm64|aarch64)
      node_arch="arm64"
      ;;
    *)
      echo "Unsupported architecture for Node.js install: $arch_name" >&2
      return 1
      ;;
  esac

  printf 'node-v%s-%s-%s.%s\n' "$node_version" "$platform" "$node_arch" "$extension"
}

install_node_user_space() {
  local node_version="${NODE_VERSION:-22.15.0}"
  local install_root="${NODE_INSTALL_ROOT:-$HOME/.local/node}"
  local archive_name=""
  local node_dist_root="${NODE_DIST_URL_ROOT:-https://nodejs.org/dist}"
  local archive_url=""
  local temp_root=""
  local archive_path=""
  local extracted_dir=""
  local target_dir="$install_root/node-v$node_version"

  if command -v npm >/dev/null 2>&1; then
    return 0
  fi

  archive_name="$(detect_node_archive "$node_version")"
  archive_url="${node_dist_root}/v${node_version}/${archive_name}"

  temp_root="$(mktemp -d "${TMPDIR:-/tmp}/codex-node-install.XXXXXX")"
  archive_path="$temp_root/$archive_name"
  trap 'rm -rf "$temp_root"' RETURN

  if ! command -v curl >/dev/null 2>&1; then
    echo "curl is required to install Node.js automatically" >&2
    return 1
  fi
  if ! command -v tar >/dev/null 2>&1; then
    echo "tar is required to install Node.js automatically" >&2
    return 1
  fi

  mkdir -p "$install_root"
  curl -fsSL "$archive_url" -o "$archive_path"
  tar -xf "$archive_path" -C "$temp_root"

  extracted_dir="$(find "$temp_root" -mindepth 1 -maxdepth 1 -type d -name 'node-v*' | head -n 1)"
  if [[ -z "$extracted_dir" ]]; then
    echo "Unable to locate extracted Node.js archive content" >&2
    return 1
  fi

  rm -rf "$target_dir"
  mv "$extracted_dir" "$target_dir"
  export PATH="$target_dir/bin:$PATH"
}
