#!/usr/bin/env bash
set -euo pipefail

has_working_node_toolchain() {
  if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    return 1
  fi

  node --version >/dev/null 2>&1 && npm --version >/dev/null 2>&1
}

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

archive_checksum() {
  local archive_path="$1"
  local checksum_output=""

  if command -v shasum >/dev/null 2>&1; then
    checksum_output="$(shasum -a 256 "$archive_path")"
  elif command -v sha256sum >/dev/null 2>&1; then
    checksum_output="$(sha256sum "$archive_path")"
  else
    echo "No SHA-256 checksum tool found (need shasum or sha256sum)" >&2
    return 1
  fi

  printf '%s\n' "$checksum_output" | awk '{print $1}'
}

verify_node_archive_checksum() {
  local archive_path="$1"
  local archive_name="$2"
  local shasums_path="$3"
  local expected_checksum=""
  local actual_checksum=""

  expected_checksum="$(awk -v archive_name="$archive_name" '$2 == archive_name { print $1; exit }' "$shasums_path")"
  if [[ -z "$expected_checksum" ]]; then
    echo "Unable to find checksum entry for $archive_name in $shasums_path" >&2
    return 1
  fi

  actual_checksum="$(archive_checksum "$archive_path")"
  if [[ "$actual_checksum" != "$expected_checksum" ]]; then
    echo "Node archive checksum verification failed for $archive_name" >&2
    return 1
  fi
}

install_node_user_space() {
  local node_version="${NODE_VERSION:-22.15.0}"
  local install_root="${NODE_INSTALL_ROOT:-$HOME/.local/node}"
  local node_dist_root="${NODE_DIST_URL_ROOT:-https://nodejs.org/dist}"
  local archive_name=""
  local archive_url=""
  local shasums_url=""
  local temp_root=""
  local archive_path=""
  local shasums_path=""
  local extracted_dir=""
  local extracted_name=""
  local target_dir="$install_root/node-v$node_version"
  local managed_bin_dir="$target_dir/bin"

  if has_working_node_toolchain; then
    return 0
  fi

  if [[ -x "$managed_bin_dir/node" && -x "$managed_bin_dir/npm" ]]; then
    if "$managed_bin_dir/node" --version >/dev/null 2>&1 && "$managed_bin_dir/npm" --version >/dev/null 2>&1; then
      export PATH="$managed_bin_dir:$PATH"
      if has_working_node_toolchain; then
        return 0
      fi
    fi
  fi

  archive_name="$(detect_node_archive "$node_version")"
  archive_url="${node_dist_root}/v${node_version}/${archive_name}"
  shasums_url="${NODE_SHASUMS_URL:-${node_dist_root}/v${node_version}/SHASUMS256.txt}"
  extracted_name="${archive_name%.tar.gz}"
  extracted_name="${extracted_name%.tar.xz}"

  if ! command -v curl >/dev/null 2>&1; then
    echo "curl is required to install Node.js automatically" >&2
    return 1
  fi
  if ! command -v tar >/dev/null 2>&1; then
    echo "tar is required to install Node.js automatically" >&2
    return 1
  fi

  temp_root="$(mktemp -d "${TMPDIR:-/tmp}/codex-node-install.XXXXXX")"
  archive_path="$temp_root/$archive_name"
  shasums_path="$temp_root/SHASUMS256.txt"
  trap 'rm -rf "$temp_root"' RETURN

  mkdir -p "$install_root"
  curl -fsSL "$archive_url" -o "$archive_path"
  curl -fsSL "$shasums_url" -o "$shasums_path"

  verify_node_archive_checksum "$archive_path" "$archive_name" "$shasums_path"

  tar -xf "$archive_path" -C "$temp_root"
  extracted_dir="$temp_root/$extracted_name"

  if [[ ! -d "$extracted_dir" ]]; then
    echo "Unable to locate extracted Node.js archive content" >&2
    return 1
  fi

  rm -rf "$target_dir"
  mv "$extracted_dir" "$target_dir"
  export PATH="$managed_bin_dir:$PATH"

  if ! has_working_node_toolchain; then
    echo "Node.js installation completed but node/npm are not runnable" >&2
    return 1
  fi
}
