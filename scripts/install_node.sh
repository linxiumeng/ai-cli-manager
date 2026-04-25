#!/usr/bin/env bash
set -euo pipefail

install_xz_tool() {
  local os_name="${1:-$(uname -s)}"

  if [[ "$os_name" != "Linux" ]]; then
    return 0
  fi

  # Try to detect package manager and install xz
  if command -v apt-get >/dev/null 2>&1; then
    echo "Detected apt-get, installing xz-utils..." >&2
    if apt-get update >/dev/null 2>&1 && apt-get install -y xz-utils >/dev/null 2>&1; then
      return 0
    fi
  elif command -v yum >/dev/null 2>&1; then
    echo "Detected yum, installing xz..." >&2
    if yum install -y xz >/dev/null 2>&1; then
      return 0
    fi
  elif command -v dnf >/dev/null 2>&1; then
    echo "Detected dnf, installing xz..." >&2
    if dnf install -y xz >/dev/null 2>&1; then
      return 0
    fi
  elif command -v apk >/dev/null 2>&1; then
    echo "Detected apk, installing xz..." >&2
    if apk add --no-cache xz >/dev/null 2>&1; then
      return 0
    fi
  elif command -v zypper >/dev/null 2>&1; then
    echo "Detected zypper, installing xz..." >&2
    if zypper install -y xz >/dev/null 2>&1; then
      return 0
    fi
  elif command -v pacman >/dev/null 2>&1; then
    echo "Detected pacman, installing xz..." >&2
    if pacman -Sy --noconfirm xz >/dev/null 2>&1; then
      return 0
    fi
  fi

  return 1
}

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

download_to_file() {
  local url="$1"
  local destination="$2"
  local timeout="${RETRY_TIMEOUT_SECONDS:-10}"

  curl -fsSL --connect-timeout "$timeout" --max-time "$timeout" "$url" -o "$destination"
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
  local node_mirror_root="${NODE_DIST_MIRROR_URL_ROOT:-https://npmmirror.com/mirrors/node}"
  local os_name="$(uname -s)"
  local archive_name=""
  local archive_url=""
  local shasums_url=""
  local fallback_archive_url=""
  local fallback_shasums_url=""
  local temp_root=""
  local archive_path=""
  local shasums_path=""
  local extracted_dir=""
  local extracted_name=""
  local target_dir="$install_root/node-v$node_version"
  local managed_bin_dir="$target_dir/bin"
  local -a archive_sources=()
  local -a shasum_sources=()
  local source_url=""
  local download_ok=0
  local checksum_ok=0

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
  fallback_archive_url="${node_mirror_root}/v${node_version}/${archive_name}"
  fallback_shasums_url="${NODE_SHASUMS_MIRROR_URL:-${node_mirror_root}/v${node_version}/SHASUMS256.txt}"
  archive_sources=("$archive_url" "$fallback_archive_url")
  shasum_sources=("$shasums_url" "$fallback_shasums_url")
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

  # Check for xz on Linux (needed for .tar.xz archives)
  if [[ "$os_name" == "Linux" ]] && ! command -v xz >/dev/null 2>&1; then
    echo "xz is required to extract Node.js on Linux. Attempting to install..." >&2
    if ! install_xz_tool; then
      echo "Node install failed: xz tool is required but could not be installed automatically." >&2
      echo "Please install xz manually:" >&2
      echo "  - Debian/Ubuntu: sudo apt-get install xz-utils" >&2
      echo "  - RHEL/CentOS/Fedora: sudo yum install xz" >&2
      echo "  - Alpine: apk add xz" >&2
      return 1
    fi
  fi

  temp_root="$(mktemp -d "${TMPDIR:-/tmp}/codex-node-install.XXXXXX")"
  archive_path="$temp_root/$archive_name"
  shasums_path="$temp_root/SHASUMS256.txt"
  trap 'rm -rf "$temp_root"' RETURN

  mkdir -p "$install_root"
  for source_url in "${archive_sources[@]}"; do
    if retry_with_backoff "download-node-archive" download_to_file "$source_url" "$archive_path"; then
      download_ok=1
      break
    fi
  done
  if (( download_ok == 0 )); then
    echo "Node install failed: could not download the Node archive from any mirror. The process stopped at the package download stage." >&2
    return 1
  fi

  for source_url in "${shasum_sources[@]}"; do
    if retry_with_backoff "download-node-checksum" download_to_file "$source_url" "$shasums_path"; then
      checksum_ok=1
      break
    fi
  done
  if (( checksum_ok == 0 )); then
    echo "Node install failed: could not download the checksum file from any mirror. The process stopped at the integrity verification stage." >&2
    return 1
  fi

  if ! verify_node_archive_checksum "$archive_path" "$archive_name" "$shasums_path"; then
    echo "Node install failed: the downloaded package did not pass checksum verification. The process stopped at the integrity verification stage." >&2
    return 1
  fi

  if ! tar -xf "$archive_path" -C "$temp_root"; then
    echo "Node install failed: the archive could not be extracted. The process stopped at the unpack stage." >&2
    return 1
  fi
  extracted_dir="$temp_root/$extracted_name"

  if [[ ! -d "$extracted_dir" ]]; then
    echo "Node install failed: extracted files could not be located. The process stopped after unpacking." >&2
    return 1
  fi

  rm -rf "$target_dir"
  mv "$extracted_dir" "$target_dir"
  export PATH="$managed_bin_dir:$PATH"

  if ! has_working_node_toolchain; then
    echo "Node install failed: node/npm are still unavailable after installation. The process stopped at the runtime validation stage." >&2
    return 1
  fi
}
