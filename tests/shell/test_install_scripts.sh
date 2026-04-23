#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/install_codex.sh"
source "$ROOT_DIR/scripts/common.sh"

temp_root="$(mktemp -d)"
original_path="$PATH"
base_path="/usr/bin:/bin:/usr/sbin:/sbin"
trap 'PATH="$original_path"; rm -rf "$temp_root"' EXIT

reset_env() {
  PATH="$base_path"
  unset NODE_INSTALL_ROOT NODE_VERSION NODE_DIST_URL_ROOT NODE_SHASUMS_URL
  unset NODE_DIST_MIRROR_URL_ROOT NODE_SHASUMS_MIRROR_URL
  unset NPM_REGISTRY_URL NPM_REGISTRY_MIRROR_URL NPM_REGISTRY_FALLBACK_URL
  RETRY_TIMEOUTS=(10 20 30)
  unset INSTALL_SCRIPT_TEST_CURL_LOG INSTALL_SCRIPT_TEST_ARCHIVE_NAME INSTALL_SCRIPT_TEST_ARCHIVE_SHA
}

make_node_stub() {
  local target="$1"
  cat > "$target" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "v22.15.0"
  exit 0
fi
echo "node stub $*"
EOF
  chmod +x "$target"
}

make_npm_stub() {
  local target="$1"
  local prefix="${2:-npm stub}"
  cat > "$target" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "--version" ]]; then
  echo "10.0.0"
  exit 0
fi
echo "$prefix \$*"
EOF
  chmod +x "$target"
}

reset_env
set +e
unsupported_os_output="$(detect_node_archive "22.15.0" "Plan9" "x86_64" 2>&1)"
unsupported_os_status=$?
set -e
[[ $unsupported_os_status -ne 0 ]] || fail "detect_node_archive should reject unsupported operating systems"
assert_contains "$unsupported_os_output" "Unsupported operating system" "unsupported operating systems should produce a clear error"

set +e
unsupported_arch_output="$(detect_node_archive "22.15.0" "Linux" "sparc" 2>&1)"
unsupported_arch_status=$?
set -e
[[ $unsupported_arch_status -ne 0 ]] || fail "detect_node_archive should reject unsupported architectures"
assert_contains "$unsupported_arch_output" "Unsupported architecture" "unsupported architectures should produce a clear error"

reset_env
reuse_root="$temp_root/reuse-node"
reuse_target="$reuse_root/node-v22.15.0/bin"
reuse_fake_bin="$temp_root/reuse-fake-bin"
mkdir -p "$reuse_target" "$reuse_fake_bin"
make_node_stub "$reuse_target/node"
make_npm_stub "$reuse_target/npm" "reuse npm stub"
cat > "$reuse_fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "curl should not run for reuse path" >&2
exit 90
EOF
chmod +x "$reuse_fake_bin/curl"
PATH="$reuse_fake_bin:$base_path"
NODE_INSTALL_ROOT="$reuse_root" NODE_VERSION="22.15.0" install_node_user_space
assert_eq "$reuse_target/node" "$(command -v node)" "install_node_user_space should reuse an existing managed node binary"
assert_eq "$reuse_target/npm" "$(command -v npm)" "install_node_user_space should reuse an existing managed npm binary"

reset_env
download_root="$temp_root/download-node"
download_fake_bin="$temp_root/download-fake-bin"
download_log="$temp_root/download-curl.log"
mkdir -p "$download_fake_bin"
cat > "$download_fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
log_file="${INSTALL_SCRIPT_TEST_CURL_LOG:?}"
printf '%s\n' "$*" >> "$log_file"
out_file=""
url=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o)
      out_file="$2"
      shift 2
      ;;
    http*)
      url="$1"
      shift
      ;;
    *)
      shift
      ;;
  esac
done

if [[ -z "$out_file" || -z "$url" ]]; then
  echo "curl stub expected output file and URL" >&2
  exit 1
fi

if [[ "$url" == *"SHASUMS256.txt" ]]; then
  printf '%s  %s\n' "${INSTALL_SCRIPT_TEST_ARCHIVE_SHA:?}" "${INSTALL_SCRIPT_TEST_ARCHIVE_NAME:?}" > "$out_file"
else
  printf 'archive payload\n' > "$out_file"
fi
EOF
chmod +x "$download_fake_bin/curl"
cat > "$download_fake_bin/shasum" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
file_path=""
for arg in "$@"; do
  case "$arg" in
    -*)
      continue
      ;;
    *)
      file_path="$arg"
      ;;
  esac
done
if [[ -z "$file_path" ]]; then
  exit 1
fi
printf '%s  %s\n' "${INSTALL_SCRIPT_TEST_ARCHIVE_SHA:?}" "$file_path"
EOF
chmod +x "$download_fake_bin/shasum"
cat > "$download_fake_bin/tar" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
archive=""
target=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -xf)
      archive="$2"
      shift 2
      ;;
    -C)
      target="$2"
      shift 2
      ;;
    *)
      shift
      ;;
  esac
done
base="$(basename "$archive")"
dir_name="${base%.tar.gz}"
dir_name="${dir_name%.tar.xz}"
mkdir -p "$target/$dir_name/bin"
cat > "$target/$dir_name/bin/node" <<'NODE'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "v22.15.0"
  exit 0
fi
echo "download node stub $*"
NODE
cat > "$target/$dir_name/bin/npm" <<'NPM'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "10.0.0"
  exit 0
fi
echo "download npm stub $*"
NPM
chmod +x "$target/$dir_name/bin/node" "$target/$dir_name/bin/npm"
EOF
chmod +x "$download_fake_bin/tar"
PATH="$download_fake_bin:$base_path"
NODE_INSTALL_ROOT="$download_root"
NODE_VERSION="22.15.0"
archive_name="$(detect_node_archive "$NODE_VERSION")"
export INSTALL_SCRIPT_TEST_ARCHIVE_NAME="$archive_name"
export INSTALL_SCRIPT_TEST_ARCHIVE_SHA="abc123valid"
export INSTALL_SCRIPT_TEST_CURL_LOG="$download_log"
NODE_DIST_URL_ROOT="https://example.invalid/node-dist"
install_node_user_space
assert_contains "$(cat "$download_log")" "SHASUMS256.txt" "install_node_user_space should fetch checksum metadata before extracting archives"
assert_eq "$download_root/node-v22.15.0/bin/node" "$(command -v node)" "download path should expose installed node in PATH"
assert_eq "$download_root/node-v22.15.0/bin/npm" "$(command -v npm)" "download path should expose installed npm in PATH"

reset_env
mismatch_root="$temp_root/mismatch-node"
mismatch_fake_bin="$temp_root/mismatch-fake-bin"
mkdir -p "$mismatch_fake_bin"
cat > "$mismatch_fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
out_file=""
url=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o)
      out_file="$2"
      shift 2
      ;;
    http*)
      url="$1"
      shift
      ;;
    *)
      shift
      ;;
  esac
done
if [[ "$url" == *"SHASUMS256.txt" ]]; then
  printf '%s  %s\n' "expected-sha" "${INSTALL_SCRIPT_TEST_ARCHIVE_NAME:?}" > "$out_file"
else
  printf 'archive payload\n' > "$out_file"
fi
EOF
chmod +x "$mismatch_fake_bin/curl"
cat > "$mismatch_fake_bin/shasum" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
file_path=""
for arg in "$@"; do
  case "$arg" in
    -*)
      continue
      ;;
    *)
      file_path="$arg"
      ;;
  esac
done
printf '%s  %s\n' "actual-sha" "$file_path"
EOF
chmod +x "$mismatch_fake_bin/shasum"
cat > "$mismatch_fake_bin/tar" <<'EOF'
#!/usr/bin/env bash
echo "tar should not run on checksum mismatch" >&2
exit 91
EOF
chmod +x "$mismatch_fake_bin/tar"
PATH="$mismatch_fake_bin:$base_path"
NODE_INSTALL_ROOT="$mismatch_root"
NODE_VERSION="22.15.0"
export INSTALL_SCRIPT_TEST_ARCHIVE_NAME="$(detect_node_archive "$NODE_VERSION")"
set +e
mismatch_output="$(install_node_user_space 2>&1)"
mismatch_status=$?
set -e
[[ $mismatch_status -ne 0 ]] || fail "install_node_user_space should fail when checksum verification does not match"
assert_contains "$mismatch_output" "checksum" "checksum mismatch failures should mention checksum verification"

source "$ROOT_DIR/scripts/install_codex.sh"
reset_env
runtime_fake_bin="$temp_root/runtime-fake-bin"
runtime_good_bin="$temp_root/runtime-good-bin"
mkdir -p "$runtime_fake_bin" "$runtime_good_bin"
cat > "$runtime_fake_bin/node" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "broken node" >&2
  exit 1
fi
echo "broken node runtime"
EOF
chmod +x "$runtime_fake_bin/node"
make_npm_stub "$runtime_fake_bin/npm" "broken npm stub"
make_node_stub "$runtime_good_bin/node"
make_npm_stub "$runtime_good_bin/npm" "good npm stub"
PATH="$runtime_fake_bin:$base_path"
install_node_user_space() {
  echo "installer invoked"
  PATH="$runtime_good_bin:$PATH"
}
runtime_output="$(run_codex_install)"
assert_contains "$runtime_output" "installer invoked" "run_codex_install should bootstrap Node when PATH tooling is not runnable"
assert_contains "$runtime_output" "good npm stub install -g @openai/codex" "run_codex_install should use npm from the validated runtime"

source "$ROOT_DIR/scripts/install_codex.sh"
reset_env
codex_present_bin="$temp_root/codex-present-bin"
mkdir -p "$codex_present_bin"
cat > "$codex_present_bin/codex" <<'EOF'
#!/usr/bin/env bash
echo "codex already installed"
EOF
chmod +x "$codex_present_bin/codex"
cat > "$codex_present_bin/npm" <<'EOF'
#!/usr/bin/env bash
echo "npm should not run when codex is already present"
exit 92
EOF
chmod +x "$codex_present_bin/npm"
PATH="$codex_present_bin:$base_path"
ensure_codex_installed

reset_env
codex_missing_bin="$temp_root/codex-missing-bin"
mkdir -p "$codex_missing_bin"
make_node_stub "$codex_missing_bin/node"
make_npm_stub "$codex_missing_bin/npm" "npm stub"
PATH="$codex_missing_bin:$base_path"
missing_output="$(ensure_codex_installed)"
assert_contains "$missing_output" "npm stub install -g @openai/codex" "ensure_codex_installed should invoke installation when codex is missing"

source "$ROOT_DIR/scripts/install_node.sh"
reset_env
mirror_fake_bin="$temp_root/mirror-fake-bin"
mirror_log="$temp_root/mirror-curl.log"
mkdir -p "$mirror_fake_bin"
cat > "$mirror_fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "${INSTALL_SCRIPT_TEST_CURL_LOG:?}"
out_file=""
url=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o)
      out_file="$2"
      shift 2
      ;;
    http*)
      url="$1"
      shift
      ;;
    *)
      shift
      ;;
  esac
done
if [[ "$url" == https://nodejs.org/* ]]; then
  exit 22
fi
if [[ "$url" == *"SHASUMS256.txt" ]]; then
  printf '%s  %s\n' "${INSTALL_SCRIPT_TEST_ARCHIVE_SHA:?}" "${INSTALL_SCRIPT_TEST_ARCHIVE_NAME:?}" > "$out_file"
else
  printf 'mirror archive payload\n' > "$out_file"
fi
EOF
chmod +x "$mirror_fake_bin/curl"
cat > "$mirror_fake_bin/shasum" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
file_path=""
for arg in "$@"; do
  case "$arg" in
    -*)
      continue
      ;;
    *)
      file_path="$arg"
      ;;
  esac
done
printf '%s  %s\n' "${INSTALL_SCRIPT_TEST_ARCHIVE_SHA:?}" "$file_path"
EOF
chmod +x "$mirror_fake_bin/shasum"
cat > "$mirror_fake_bin/tar" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
archive=""
target=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -xf)
      archive="$2"
      shift 2
      ;;
    -C)
      target="$2"
      shift 2
      ;;
    *)
      shift
      ;;
  esac
done
base="$(basename "$archive")"
dir_name="${base%.tar.gz}"
dir_name="${dir_name%.tar.xz}"
mkdir -p "$target/$dir_name/bin"
cat > "$target/$dir_name/bin/node" <<'NODE'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "v22.15.0"
  exit 0
fi
echo "mirror node stub $*"
NODE
cat > "$target/$dir_name/bin/npm" <<'NPM'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "10.0.0"
  exit 0
fi
echo "mirror npm stub $*"
NPM
chmod +x "$target/$dir_name/bin/node" "$target/$dir_name/bin/npm"
EOF
chmod +x "$mirror_fake_bin/tar"
PATH="$mirror_fake_bin:$base_path"
NODE_INSTALL_ROOT="$temp_root/mirror-node-root"
NODE_VERSION="22.15.0"
export INSTALL_SCRIPT_TEST_ARCHIVE_NAME="$(detect_node_archive "$NODE_VERSION")"
export INSTALL_SCRIPT_TEST_ARCHIVE_SHA="mirror-sha"
export INSTALL_SCRIPT_TEST_CURL_LOG="$mirror_log"
install_node_user_space
mirror_invocation_log="$(cat "$mirror_log")"
assert_contains "$mirror_invocation_log" "https://nodejs.org/dist/" "install_node_user_space should try the primary Node.js host first"
assert_contains "$mirror_invocation_log" "https://npmmirror.com/mirrors/node/" "install_node_user_space should fall back to the China-friendly Node mirror"

reset_env
retry_state_file="$temp_root/retry-state.txt"
cat > "$temp_root/retry-command.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
state_file="$1"
count=0
if [[ -f "$state_file" ]]; then
  count="$(cat "$state_file")"
fi
count=$((count + 1))
printf '%s' "$count" > "$state_file"
if [[ "$count" -lt 3 ]]; then
  exit 1
fi
EOF
chmod +x "$temp_root/retry-command.sh"
retry_output="$(RETRY_TIMEOUTS=(10 20 30); retry_with_backoff "demo-stage" "$temp_root/retry-command.sh" "$retry_state_file" 2>&1)"
assert_contains "$retry_output" 'Stage "demo-stage" did not complete in 10s. Retrying (2/3)...' "retry_with_backoff should explain the first retry wait"
assert_contains "$retry_output" 'Stage "demo-stage" did not complete in 20s. Retrying (3/3)...' "retry_with_backoff should explain the second retry wait"
assert_eq "3" "$(cat "$retry_state_file")" "retry_with_backoff should retry until the command succeeds"
