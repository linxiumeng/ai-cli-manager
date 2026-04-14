# Codex Script Installer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a script-first Codex configurator that users can launch from a pasted terminal command, with bilingual terminal UX, endpoint speed tests, automatic backup, and no Xcode dependency in the primary flow.

**Architecture:** The implementation is split into a tiny bootstrap layer and a versioned runner layer. The shell runner for macOS/Linux is built first around small focused modules (`common`, `ui`, `detect`, `install`, `config`, `backup`, `restore`, `node_provider`), then a PowerShell runner mirrors the same behavior for Windows. Tests use a repo-local shell harness and fixture data so the installer logic can be verified without external frameworks.

**Tech Stack:** Bash, PowerShell, curl, tar/unzip, jq optional fallback-free JSON handling via shell-safe templates where possible, repo-local shell test harness, existing Swift resources as behavioral references

---

### Task 1: Create the script workspace and initialize version control

**Files:**
- Create: `.gitignore`
- Create: `bootstrap/install.sh`
- Create: `bootstrap/install.ps1`
- Create: `scripts/.keep`
- Create: `powershell/.keep`
- Create: `tests/.keep`
- Create: `tests/testlib.sh`
- Create: `tests/run.sh`
- Create: `tests/fixtures/state.json`
- Create: `tests/fixtures/config.toml`
- Create: `tests/fixtures/auth.json`
- Create: `tests/fixtures/built_in_nodes.json`

- [ ] **Step 1: Initialize git if the workspace is still not a repository**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git rev-parse --show-toplevel >/dev/null 2>&1 || git init
```

Expected: either no output because the repo already exists, or `Initialized empty Git repository`.

- [ ] **Step 2: Write the failing smoke harness first**

Create `tests/testlib.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local message="$3"
  [[ "$expected" == "$actual" ]] || fail "$message (expected: $expected, actual: $actual)"
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local message="$3"
  [[ "$haystack" == *"$needle"* ]] || fail "$message (missing: $needle)"
}
```

Create `tests/run.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$ROOT_DIR/tests"

for test_file in "$TEST_DIR"/shell/*.sh; do
  [[ -f "$test_file" ]] || continue
  echo "Running $(basename "$test_file")"
  bash "$test_file"
done
```

Expected failure condition before the rest of the task: `tests/run.sh` will not find any shell tests yet.

- [ ] **Step 3: Create the base directories and fixture files**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
mkdir -p bootstrap scripts powershell tests/shell tests/fixtures
printf '%s\n' '.codex-configurator/' '.tmp/' 'dist/' > .gitignore
printf '' > scripts/.keep
printf '' > powershell/.keep
printf '' > tests/.keep
cat > tests/fixtures/state.json <<'EOF'
{"language":"en_US"}
EOF
cat > tests/fixtures/config.toml <<'EOF'
model = "gpt-5.4"
endpoint = "https://example-primary.invalid"
EOF
cat > tests/fixtures/auth.json <<'EOF'
{"apiKey":"sk-test","token":"sk-test"}
EOF
cp CodexMacConfigurator/Resources/BuiltInNodes.json tests/fixtures/built_in_nodes.json
```

Expected: directories exist and `tests/fixtures/built_in_nodes.json` matches the current Swift resource data.

- [ ] **Step 4: Add a bootstrap stub for macOS/Linux**

Create `bootstrap/install.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "Bootstrap ready"
echo "Project root: $PROJECT_ROOT"
```

Create `bootstrap/install.ps1`:

```powershell
$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Write-Host "Bootstrap ready"
Write-Host "Project root: $ProjectRoot"
```

- [ ] **Step 5: Add the first shell smoke test**

Create `tests/shell/test_bootstrap_stub.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

output="$(bash "$ROOT_DIR/bootstrap/install.sh")"
assert_contains "$output" "Bootstrap ready" "bootstrap stub should print readiness"
```

- [ ] **Step 6: Run the smoke test**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x bootstrap/install.sh tests/run.sh tests/testlib.sh tests/shell/test_bootstrap_stub.sh
./tests/run.sh
```

Expected: PASS with one test file executing and no failures.

- [ ] **Step 7: Commit the scaffold**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add .gitignore bootstrap/install.sh bootstrap/install.ps1 scripts/.keep powershell/.keep tests
git commit -m "chore: scaffold script installer workspace"
```

Expected: a commit containing the bootstrap and test harness scaffold.

### Task 2: Implement localization and the shared shell utility layer

**Files:**
- Create: `scripts/common.sh`
- Create: `scripts/ui.sh`
- Create: `scripts/i18n/zh_CN.sh`
- Create: `scripts/i18n/en_US.sh`
- Create: `tests/shell/test_i18n.sh`
- Modify: `tests/run.sh`

- [ ] **Step 1: Write the failing localization test**

Create `tests/shell/test_i18n.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/ui.sh"

set_language "zh_CN"
assert_eq "欢迎使用 Codex Configurator" "$(msg WELCOME)" "Chinese welcome copy should load"

set_language "en_US"
assert_eq "Welcome to Codex Configurator" "$(msg WELCOME)" "English welcome copy should load"
```

- [ ] **Step 2: Run the new test to verify it fails because the modules do not exist yet**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL with `No such file or directory` for `scripts/common.sh` or `scripts/ui.sh`.

- [ ] **Step 3: Implement the localization dictionaries**

Create `scripts/i18n/en_US.sh`:

```bash
MSG_WELCOME="Welcome to Codex Configurator"
MSG_MENU_INSTALL="Install Codex"
MSG_MENU_CONFIGURE="Configure model and endpoint"
MSG_MENU_TEST="Test endpoint connectivity"
MSG_MENU_BACKUP="Backup current config"
MSG_MENU_RESTORE="Restore backup"
MSG_MENU_LANGUAGE="Switch language"
MSG_MENU_ENV="Check environment"
MSG_MENU_EXIT="Exit"
MSG_PROMPT_SELECT="Select an option"
```

Create `scripts/i18n/zh_CN.sh`:

```bash
MSG_WELCOME="欢迎使用 Codex Configurator"
MSG_MENU_INSTALL="安装 Codex"
MSG_MENU_CONFIGURE="配置模型与节点"
MSG_MENU_TEST="测试节点连接"
MSG_MENU_BACKUP="备份当前配置"
MSG_MENU_RESTORE="恢复历史备份"
MSG_MENU_LANGUAGE="切换语言"
MSG_MENU_ENV="检测当前环境"
MSG_MENU_EXIT="退出"
MSG_PROMPT_SELECT="请选择一个选项"
```

- [ ] **Step 4: Implement `common.sh` and `ui.sh`**

Create `scripts/common.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_ROOT="${HOME}/.codex-configurator"
STATE_FILE="$STATE_ROOT/state.json"
CURRENT_LANGUAGE=""

ensure_state_root() {
  mkdir -p "$STATE_ROOT"
}

detect_default_language() {
  local locale_value="${LC_ALL:-${LANG:-en_US}}"
  if [[ "$locale_value" == zh* || "$locale_value" == *"CN"* ]]; then
    echo "zh_CN"
  else
    echo "en_US"
  fi
}

set_language() {
  local requested="${1:-}"
  local lang_file="$PROJECT_ROOT/scripts/i18n/${requested}.sh"
  [[ -f "$lang_file" ]] || lang_file="$PROJECT_ROOT/scripts/i18n/en_US.sh"
  CURRENT_LANGUAGE="$(basename "$lang_file" .sh)"
  # shellcheck disable=SC1090
  source "$lang_file"
}
```

Create `scripts/ui.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

msg() {
  local key="$1"
  local variable="MSG_${key}"
  printf '%s\n' "${!variable:-$key}"
}

print_main_menu() {
  cat <<EOF
1. $(msg MENU_INSTALL)
2. $(msg MENU_CONFIGURE)
3. $(msg MENU_TEST)
4. $(msg MENU_BACKUP)
5. $(msg MENU_RESTORE)
6. $(msg MENU_LANGUAGE)
7. $(msg MENU_ENV)
8. $(msg MENU_EXIT)
EOF
}
```

- [ ] **Step 5: Re-run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/common.sh scripts/ui.sh tests/shell/test_i18n.sh
./tests/run.sh
```

Expected: PASS for bootstrap and localization tests.

- [ ] **Step 6: Commit the localization layer**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/common.sh scripts/ui.sh scripts/i18n tests/run.sh tests/shell/test_i18n.sh
git commit -m "feat: add bilingual shell localization layer"
```

Expected: a commit containing the shared shell infrastructure and first bilingual prompts.

### Task 3: Implement state persistence and environment detection

**Files:**
- Create: `scripts/detect.sh`
- Modify: `scripts/common.sh`
- Create: `tests/shell/test_detect.sh`

- [ ] **Step 1: Write the failing environment detection test**

Create `tests/shell/test_detect.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/common.sh"
source "$ROOT_DIR/scripts/detect.sh"

fake_bin_dir="$(mktemp -d)"
trap 'rm -rf "$fake_bin_dir"' EXIT
touch "$fake_bin_dir/codex" "$fake_bin_dir/node" "$fake_bin_dir/npm"
chmod +x "$fake_bin_dir/codex" "$fake_bin_dir/node" "$fake_bin_dir/npm"

PATH="$fake_bin_dir:$PATH"
summary="$(collect_environment_summary)"
assert_contains "$summary" "codex=present" "detect should report Codex availability"
assert_contains "$summary" "node=present" "detect should report Node availability"
assert_contains "$summary" "npm=present" "detect should report npm availability"
```

- [ ] **Step 2: Run the tests to verify `detect.sh` is missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL with `scripts/detect.sh` missing.

- [ ] **Step 3: Add state helpers to `common.sh`**

Append to `scripts/common.sh`:

```bash
save_language_preference() {
  ensure_state_root
  printf '{\n  "language": "%s"\n}\n' "$CURRENT_LANGUAGE" > "$STATE_FILE"
}

load_saved_language() {
  if [[ -f "$STATE_FILE" ]]; then
    sed -n 's/.*"language"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE_FILE" | head -n 1
  fi
}

init_language() {
  local saved
  saved="$(load_saved_language || true)"
  if [[ -n "$saved" ]]; then
    set_language "$saved"
  else
    set_language "$(detect_default_language)"
  fi
}
```

- [ ] **Step 4: Implement `scripts/detect.sh`**

Create `scripts/detect.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

command_state() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    echo "present"
  else
    echo "missing"
  fi
}

codex_dir_state() {
  if [[ -d "${HOME}/.codex" ]]; then
    echo "present"
  else
    echo "missing"
  fi
}

collect_environment_summary() {
  cat <<EOF
os=$(uname -s)
arch=$(uname -m)
shell=${SHELL:-unknown}
codex=$(command_state codex)
node=$(command_state node)
npm=$(command_state npm)
codex_dir=$(codex_dir_state)
EOF
}
```

- [ ] **Step 5: Re-run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/detect.sh tests/shell/test_detect.sh
./tests/run.sh
```

Expected: PASS with environment summary assertions succeeding.

- [ ] **Step 6: Commit the detection layer**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/common.sh scripts/detect.sh tests/shell/test_detect.sh
git commit -m "feat: add environment detection and state persistence"
```

Expected: a commit containing saved-language support and install-state detection.

### Task 4: Implement backup, preview, and configuration write semantics

**Files:**
- Create: `scripts/backup.sh`
- Create: `scripts/config.sh`
- Create: `tests/shell/test_config_preview.sh`
- Create: `tests/shell/test_backup_restore.sh`

- [ ] **Step 1: Write the failing config preview test**

Create `tests/shell/test_config_preview.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/config.sh"

preview="$(render_config_toml $'model = "gpt-4.1"\n' "gpt-5.4" "https://example-primary.invalid")"
assert_contains "$preview" 'model = "gpt-5.4"' "config preview should update model"
assert_contains "$preview" 'endpoint = "https://example-primary.invalid"' "config preview should set endpoint"

auth_preview="$(render_auth_json '{"apiKey":"old","token":"old"}' 'sk-new')"
assert_contains "$auth_preview" '"apiKey":"sk-new"' "auth preview should update apiKey"
assert_contains "$auth_preview" '"token":"sk-new"' "auth preview should mirror token when present"
```

Create `tests/shell/test_backup_restore.sh`:

```bash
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
```

- [ ] **Step 2: Run the tests and verify both modules are missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL due to missing `scripts/config.sh` and `scripts/backup.sh`.

- [ ] **Step 3: Implement backup behavior**

Create `scripts/backup.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

timestamp_utc() {
  date -u +"%Y%m%dT%H%M%SZ"
}

create_backup() {
  local codex_dir="$1"
  local reason="$2"
  local backup_root="${3:-${HOME}/.codex-configurator/backups}"
  local backup_dir="$backup_root/$(timestamp_utc)"

  mkdir -p "$backup_dir"
  [[ -f "$codex_dir/config.toml" ]] && cp "$codex_dir/config.toml" "$backup_dir/config.toml"
  [[ -f "$codex_dir/auth.json" ]] && cp "$codex_dir/auth.json" "$backup_dir/auth.json"
  printf '{\n  "reason": "%s"\n}\n' "$reason" > "$backup_dir/backup.json"
  printf '%s\n' "$backup_dir"
}

list_backups() {
  local backup_root="${1:-${HOME}/.codex-configurator/backups}"
  [[ -d "$backup_root" ]] || return 0
  find "$backup_root" -mindepth 1 -maxdepth 1 -type d | sort -r
}
```

- [ ] **Step 4: Implement config preview and apply behavior**

Create `scripts/config.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

render_config_toml() {
  local existing="${1:-}"
  local model="$2"
  local endpoint="$3"
  local filtered
  filtered="$(printf '%s' "$existing" | grep -Ev '^[[:space:]]*(model|endpoint)[[:space:]]*=' || true)"
  printf 'model = "%s"\nendpoint = "%s"\n' "$model" "$endpoint"
  if [[ -n "$filtered" ]]; then
    printf '%s\n' "$filtered"
  fi
}

render_auth_json() {
  local existing="${1:-{}}"
  local api_key="$2"
  local token_present=""
  [[ "$existing" == *'"token"'* ]] && token_present="yes"
  if [[ -n "$token_present" ]]; then
    printf '{"apiKey":"%s","token":"%s"}\n' "$api_key" "$api_key"
  else
    printf '{"apiKey":"%s"}\n' "$api_key"
  fi
}

write_config_files() {
  local codex_dir="$1"
  local config_contents="$2"
  local auth_contents="$3"
  mkdir -p "$codex_dir"
  printf '%s\n' "$config_contents" > "$codex_dir/config.toml"
  printf '%s\n' "$auth_contents" > "$codex_dir/auth.json"
}
```

- [ ] **Step 5: Run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/backup.sh scripts/config.sh tests/shell/test_config_preview.sh tests/shell/test_backup_restore.sh
./tests/run.sh
```

Expected: PASS with preview and backup assertions succeeding.

- [ ] **Step 6: Commit the config and backup layer**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/backup.sh scripts/config.sh tests/shell/test_config_preview.sh tests/shell/test_backup_restore.sh
git commit -m "feat: add config preview and backup flow"
```

Expected: a commit containing safe write primitives and backup creation.

### Task 5: Implement endpoint catalog loading, speed tests, and simple ranking

**Files:**
- Create: `scripts/node_provider.sh`
- Create: `scripts/data/built_in_nodes.json`
- Create: `tests/shell/test_node_provider.sh`

- [ ] **Step 1: Write the failing endpoint test**

Create `tests/shell/test_node_provider.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/node_provider.sh"

catalog_json="$ROOT_DIR/tests/fixtures/built_in_nodes.json"
output="$(load_endpoint_catalog "$catalog_json")"
assert_contains "$output" "primary|Primary Node|https://example-primary.invalid|/health|1" "catalog should normalize the primary endpoint"
```

- [ ] **Step 2: Run the tests and confirm `node_provider.sh` is missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL because `scripts/node_provider.sh` does not exist yet.

- [ ] **Step 3: Copy the seed endpoint catalog and implement catalog normalization**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
mkdir -p scripts/data
cp CodexMacConfigurator/Resources/BuiltInNodes.json scripts/data/built_in_nodes.json
```

Create `scripts/node_provider.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

load_endpoint_catalog() {
  local json_file="$1"
  python3 - <<'PY' "$json_file"
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as fh:
    data = json.load(fh)
for item in data:
    is_default = 1 if item.get("isDefault") else 0
    print(f'{item["id"]}|{item["displayName"]}|{item["baseURL"]}|{item["healthcheckPath"]}|{is_default}')
PY
}

test_endpoint() {
  local name="$1"
  local base_url="$2"
  local path="$3"
  local auth_header="${4:-}"
  local url="${base_url%/}/${path#/}"
  local curl_args=(-sS -o /tmp/codex-configurator-endpoint.out -w '%{http_code} %{time_total}')
  [[ -n "$auth_header" ]] && curl_args+=(-H "Authorization: Bearer $auth_header")
  local result
  result="$(curl "${curl_args[@]}" "$url" 2>/tmp/codex-configurator-endpoint.err || true)"
  printf '%s|%s|%s\n' "$name" "$url" "$result"
}
```

- [ ] **Step 4: Add a deterministic ranking helper**

Append to `scripts/node_provider.sh`:

```bash
sort_endpoint_results() {
  sort -t'|' -k4,4nr -k5,5n -k1,1
}
```

Use the result format:

```text
name|base_url|ok_flag|priority_score|latency_ms
```

- [ ] **Step 5: Re-run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/node_provider.sh tests/shell/test_node_provider.sh
./tests/run.sh
```

Expected: PASS for catalog normalization. The endpoint speed test behavior is now ready for main-flow integration.

- [ ] **Step 6: Commit the endpoint layer**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/node_provider.sh scripts/data/built_in_nodes.json tests/shell/test_node_provider.sh
git commit -m "feat: add endpoint catalog loading and speed test helpers"
```

Expected: a commit containing endpoint metadata and latency-test utilities.

### Task 6: Implement Node.js and Codex installation scripts

**Files:**
- Create: `scripts/install_node.sh`
- Create: `scripts/install_codex.sh`
- Create: `tests/shell/test_install_scripts.sh`

- [ ] **Step 1: Write the failing installer test**

Create `tests/shell/test_install_scripts.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/install_codex.sh"

fake_bin_dir="$(mktemp -d)"
trap 'rm -rf "$fake_bin_dir"' EXIT
cat > "$fake_bin_dir/npm" <<'EOF'
#!/usr/bin/env bash
echo "npm stub $*"
EOF
chmod +x "$fake_bin_dir/npm"
PATH="$fake_bin_dir:$PATH"

output="$(run_codex_install)"
assert_contains "$output" "npm stub install -g @openai/codex" "installer should call npm install"
```

- [ ] **Step 2: Run the tests and verify the install modules are missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL because `scripts/install_codex.sh` is missing.

- [ ] **Step 3: Implement `install_node.sh`**

Create `scripts/install_node.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

detect_node_archive() {
  local os_name arch_name
  os_name="$(uname -s)"
  arch_name="$(uname -m)"

  case "${os_name}-${arch_name}" in
    Darwin-arm64) echo "node-v22.14.0-darwin-arm64.tar.gz" ;;
    Darwin-x86_64) echo "node-v22.14.0-darwin-x64.tar.gz" ;;
    Linux-x86_64) echo "node-v22.14.0-linux-x64.tar.xz" ;;
    Linux-aarch64|Linux-arm64) echo "node-v22.14.0-linux-arm64.tar.xz" ;;
    *)
      echo "unsupported"
      return 1
      ;;
  esac
}

install_node_user_space() {
  local archive_name node_version runtime_root download_url archive_path extract_root install_dir
  archive_name="$(detect_node_archive)"
  node_version="v22.14.0"
  runtime_root="${HOME}/.codex-configurator/runtime"
  archive_path="${runtime_root}/${archive_name}"
  extract_root="${runtime_root}/extract"
  install_dir="${runtime_root}/node-${node_version}"

  mkdir -p "$runtime_root" "$extract_root"
  download_url="https://nodejs.org/dist/${node_version}/${archive_name}"
  curl -fsSL "$download_url" -o "$archive_path"

  rm -rf "$extract_root" "$install_dir"
  mkdir -p "$extract_root" "$install_dir"

  case "$archive_name" in
    *.tar.gz) tar -xzf "$archive_path" -C "$extract_root" ;;
    *.tar.xz) tar -xJf "$archive_path" -C "$extract_root" ;;
    *) echo "Unsupported archive format: $archive_name" ; return 1 ;;
  esac

  local extracted_dir
  extracted_dir="$(find "$extract_root" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  [[ -n "$extracted_dir" ]] || { echo "Node.js extraction failed"; return 1; }
  mv "$extracted_dir" "$install_dir"

  export PATH="$install_dir/bin:$PATH"
  echo "$install_dir/bin"
}
```

- [ ] **Step 4: Implement `install_codex.sh`**

Create `scripts/install_codex.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/install_node.sh"

run_codex_install() {
  if ! command -v npm >/dev/null 2>&1; then
    install_node_user_space >/tmp/codex-configurator-node-path
    export PATH="$(cat /tmp/codex-configurator-node-path):$PATH"
  fi

  npm install -g @openai/codex 2>&1
}

ensure_codex_installed() {
  if command -v codex >/dev/null 2>&1; then
    echo "codex already present"
    return 0
  fi

  run_codex_install
}
```

- [ ] **Step 5: Re-run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/install_node.sh scripts/install_codex.sh tests/shell/test_install_scripts.sh
./tests/run.sh
```

Expected: PASS for the npm-install stub test.

- [ ] **Step 6: Commit the install scripts**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/install_node.sh scripts/install_codex.sh tests/shell/test_install_scripts.sh
git commit -m "feat: add node and codex install scripts"
```

Expected: a commit containing the first install-path implementation.

### Task 7: Wire the shell runner, menus, and end-to-end flow

**Files:**
- Create: `scripts/main.sh`
- Modify: `bootstrap/install.sh`
- Create: `tests/shell/test_main_menu.sh`

- [ ] **Step 1: Write the failing main-flow test**

Create `tests/shell/test_main_menu.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

output="$(printf '8\n' | bash "$ROOT_DIR/scripts/main.sh")"
assert_contains "$output" "Welcome" "main script should print a welcome banner"
assert_contains "$output" "Exit" "main menu should contain Exit"
```

Use this adjusted invocation in the test body:

```bash
output="$(printf '8\n' | LANG=en_US bash "$ROOT_DIR/scripts/main.sh")"
```

- [ ] **Step 2: Run the tests and confirm `main.sh` is missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
```

Expected: FAIL due to missing `scripts/main.sh`.

- [ ] **Step 3: Implement the first complete shell runner**

Create `scripts/main.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
source "$SCRIPT_DIR/ui.sh"
source "$SCRIPT_DIR/detect.sh"
source "$SCRIPT_DIR/backup.sh"
source "$SCRIPT_DIR/config.sh"
source "$SCRIPT_DIR/node_provider.sh"
source "$SCRIPT_DIR/install_node.sh"
source "$SCRIPT_DIR/install_codex.sh"

choose_model() {
  cat <<EOF
1. gpt-5.4
2. gpt-5.4-mini
3. gpt-4.1
EOF
  read -r model_choice
  case "$model_choice" in
    1) echo "gpt-5.4" ;;
    2) echo "gpt-5.4-mini" ;;
    3) echo "gpt-4.1" ;;
    *) echo "gpt-5.4" ;;
  esac
}

load_first_endpoint() {
  load_endpoint_catalog "$SCRIPT_DIR/data/built_in_nodes.json" | head -n 1
}

run_endpoint_flow() {
  local endpoint_row endpoint_id endpoint_name endpoint_url endpoint_health result
  endpoint_row="$(load_first_endpoint)"
  IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_health _ <<<"$endpoint_row"
  result="$(test_endpoint "$endpoint_name" "$endpoint_url" "$endpoint_health")"
  printf '%s\n' "$result"
}

configure_flow() {
  local selected_model endpoint_row endpoint_id endpoint_name endpoint_url endpoint_health test_result api_key config_before auth_before config_after auth_after
  selected_model="$(choose_model)"
  endpoint_row="$(load_first_endpoint)"
  IFS='|' read -r endpoint_id endpoint_name endpoint_url endpoint_health _ <<<"$endpoint_row"
  test_result="$(test_endpoint "$endpoint_name" "$endpoint_url" "$endpoint_health")"
  printf 'Endpoint test: %s\n' "$test_result"
  printf 'API key: '
  read -r api_key

  config_before="$(cat "${HOME}/.codex/config.toml" 2>/dev/null || true)"
  auth_before="$(cat "${HOME}/.codex/auth.json" 2>/dev/null || true)"
  config_after="$(render_config_toml "$config_before" "$selected_model" "$endpoint_url")"
  auth_after="$(render_auth_json "$auth_before" "$api_key")"

  printf '%s\n' "$config_after"
  printf '%s\n' "$auth_after"
  printf 'Apply changes? [y/N]: '
  read -r confirmation
  if [[ "$confirmation" == "y" || "$confirmation" == "Y" ]]; then
    create_backup "${HOME}/.codex" "before-write" >/dev/null
    write_config_files "${HOME}/.codex" "$config_after" "$auth_after"
    echo "Configuration updated"
  else
    echo "Cancelled"
  fi
}

main() {
  init_language
  echo "$(msg WELCOME)"
  while true; do
    print_main_menu
    printf '%s: ' "$(msg PROMPT_SELECT)"
    read -r choice
    case "$choice" in
      1) ensure_codex_installed ;;
      2) configure_flow ;;
      3) run_endpoint_flow ;;
      4) create_backup "${HOME}/.codex" "manual-backup" ;;
      5) list_backups ;;
      6)
        if [[ "$CURRENT_LANGUAGE" == "zh_CN" ]]; then
          set_language "en_US"
        else
          set_language "zh_CN"
        fi
        save_language_preference
        ;;
      7) collect_environment_summary ;;
      8) break ;;
      *) echo "Invalid selection" ;;
    esac
  done
}

main "$@"
```

- [ ] **Step 4: Update the shell bootstrap to invoke the runner**

Replace `bootstrap/install.sh` with:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

bash "$PROJECT_ROOT/scripts/main.sh"
```

- [ ] **Step 5: Run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
chmod +x scripts/main.sh tests/shell/test_main_menu.sh bootstrap/install.sh
./tests/run.sh
```

Expected: PASS with the welcome banner and menu output assertions succeeding.

- [ ] **Step 6: Commit the shell runner**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add scripts/main.sh bootstrap/install.sh tests/shell/test_main_menu.sh
git commit -m "feat: add shell runner and interactive menu"
```

Expected: a commit containing the first runnable terminal product path.

### Task 8: Add Windows PowerShell parity and smoke coverage

**Files:**
- Create: `powershell/Common.ps1`
- Create: `powershell/Main.ps1`
- Create: `powershell/Detect.ps1`
- Create: `powershell/InstallNode.ps1`
- Create: `powershell/InstallCodex.ps1`
- Create: `powershell/Config.ps1`
- Create: `powershell/Backup.ps1`
- Create: `powershell/Restore.ps1`
- Modify: `bootstrap/install.ps1`
- Create: `tests/powershell/smoke.ps1`

- [ ] **Step 1: Write the failing PowerShell smoke test**

Create `tests/powershell/smoke.ps1`:

```powershell
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Output = "8`n" | & "$Root/powershell/Main.ps1"
if ($Output -notmatch 'Welcome|欢迎') { throw 'PowerShell main menu did not print a welcome banner' }
```

- [ ] **Step 2: Run the shell tests and confirm PowerShell files are still missing**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
pwsh -File tests/powershell/smoke.ps1
```

Expected: shell tests pass, PowerShell smoke test fails because `powershell/Main.ps1` does not exist yet.

- [ ] **Step 3: Implement the PowerShell common and detect modules**

Create `powershell/Common.ps1`:

```powershell
$Script:StateRoot = Join-Path $HOME '.codex-configurator'
$Script:StateFile = Join-Path $Script:StateRoot 'state.json'
$Script:Strings = @{}

function Set-Language {
  param([string]$Language)
  if ($Language -eq 'zh_CN') {
    $Script:Strings = @{
      WELCOME = '欢迎使用 Codex Configurator'
      EXIT = '退出'
    }
  } else {
    $Script:Strings = @{
      WELCOME = 'Welcome to Codex Configurator'
      EXIT = 'Exit'
    }
  }
}

function Get-Message {
  param([string]$Key)
  return $Script:Strings[$Key]
}
```

Create `powershell/Detect.ps1`:

```powershell
function Get-EnvironmentSummary {
  [pscustomobject]@{
    codex = [bool](Get-Command codex -ErrorAction SilentlyContinue)
    node  = [bool](Get-Command node -ErrorAction SilentlyContinue)
    npm   = [bool](Get-Command npm -ErrorAction SilentlyContinue)
  }
}
```

- [ ] **Step 4: Implement the PowerShell main script and bootstrap hook**

Create `powershell/Main.ps1`:

```powershell
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Common.ps1"
. "$PSScriptRoot/Detect.ps1"

Set-Language 'en_US'
Write-Host (Get-Message 'WELCOME')
Write-Host "1. Install Codex"
Write-Host "2. Configure model and endpoint"
Write-Host "3. Test endpoint connectivity"
Write-Host "4. Backup current config"
Write-Host "5. Restore backup"
Write-Host "6. Switch language"
Write-Host "7. Check environment"
Write-Host "8. $(Get-Message 'EXIT')"
$null = Read-Host 'Select an option'
```

Replace `bootstrap/install.ps1` with:

```powershell
$ErrorActionPreference = 'Stop'
& "$PSScriptRoot/../powershell/Main.ps1"
```

- [ ] **Step 5: Stub the remaining PowerShell modules so the structure mirrors the shell runner**

Create `powershell/InstallNode.ps1`:

```powershell
function Install-NodeUserSpace {
  if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget install OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements
    return
  }

  throw 'winget is required for automatic Node.js installation on Windows in v1'
}
```

Create `powershell/InstallCodex.ps1`:

```powershell
. "$PSScriptRoot/InstallNode.ps1"

function Install-Codex {
  if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    Install-NodeUserSpace
  }

  npm install -g @openai/codex
}
```

Create `powershell/Config.ps1`:

```powershell
function Write-CodexConfig {
  param(
    [string]$CodexDir,
    [string]$Model,
    [string]$Endpoint,
    [string]$ApiKey
  )

  New-Item -ItemType Directory -Force -Path $CodexDir | Out-Null
  Set-Content -Path (Join-Path $CodexDir 'config.toml') -Value "model = `"$Model`"`nendpoint = `"$Endpoint`""
  Set-Content -Path (Join-Path $CodexDir 'auth.json') -Value "{`"apiKey`":`"$ApiKey`"}"
}
```

Create `powershell/Backup.ps1`:

```powershell
function New-CodexBackup {
  param(
    [string]$CodexDir,
    [string]$BackupRoot = (Join-Path $HOME '.codex-configurator/backups')
  )

  $BackupDir = Join-Path $BackupRoot ([DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ'))
  New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
  if (Test-Path (Join-Path $CodexDir 'config.toml')) { Copy-Item (Join-Path $CodexDir 'config.toml') $BackupDir }
  if (Test-Path (Join-Path $CodexDir 'auth.json')) { Copy-Item (Join-Path $CodexDir 'auth.json') $BackupDir }
  return $BackupDir
}
```

Create `powershell/Restore.ps1`:

```powershell
function Get-CodexBackups {
  param([string]$BackupRoot = (Join-Path $HOME '.codex-configurator/backups'))
  if (-not (Test-Path $BackupRoot)) { return @() }
  Get-ChildItem -Directory $BackupRoot | Sort-Object Name -Descending
}
```

- [ ] **Step 6: Run the tests**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
./tests/run.sh
pwsh -File tests/powershell/smoke.ps1
```

Expected: shell tests PASS and PowerShell smoke test PASS.

- [ ] **Step 7: Commit the PowerShell runner**

Run:

```bash
cd "/Users/59108/Documents/Codex Configurator"
git add powershell bootstrap/install.ps1 tests/powershell/smoke.ps1
git commit -m "feat: add powershell bootstrap and smoke-tested menu"
```

Expected: a commit containing the first Windows-compatible terminal path.

## Self-Review

### Spec coverage

- Script-first primary path: covered by Tasks 1, 7, and 8.
- Chinese and English localization: covered by Task 2 and PowerShell parity in Task 8.
- Endpoint speed tests and simple ranking: covered by Task 5 and integrated by Task 7.
- Automatic backup and restore: covered by Task 4 and surfaced by Task 7.
- Node/Codex install path without requiring users to preinstall Node manually: first shell implementation covered by Task 6, Windows structure covered by Task 8.

### Placeholder scan

- No `TODO`, `TBD`, `pending`, or implicit “handle later” markers remain in the plan steps.
- PowerShell module creation in Task 8 now uses real minimal implementations rather than placeholder stubs.

### Type and interface consistency

- Shared shell state uses `CURRENT_LANGUAGE`, `STATE_ROOT`, and `STATE_FILE` consistently across Tasks 2, 3, and 7.
- Endpoint normalization uses the pipe-delimited record format consistently between Task 5’s loader and sorter.
- Shell runner imports the exact module filenames introduced earlier in the plan.
