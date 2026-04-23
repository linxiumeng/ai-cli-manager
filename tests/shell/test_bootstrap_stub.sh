#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"

temp_root=""
runner_root=""
temp_home=""
server_log=""
server_pid=""

cleanup() {
  rm -rf "$temp_root" "$runner_root" "$temp_home"
  rm -f "$server_log"
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
  fi
}

trap cleanup EXIT

assert_contains_any() {
  local haystack="$1"
  local message="$2"
  shift 2

  local needle=""
  for needle in "$@"; do
    if [[ "$haystack" == *"$needle"* ]]; then
      return 0
    fi
  done

  fail "$message"
}

output="$(bash "$ROOT_DIR/bootstrap/install.sh")"
assert_contains "$output" "Bootstrap ready" "bootstrap stub should print readiness"
assert_contains "$output" "Project root: $ROOT_DIR" "bootstrap stub should print project root"

streamed_output="$(cd "$ROOT_DIR" && cat "$ROOT_DIR/bootstrap/install.sh" | bash)"
assert_contains "$streamed_output" "Bootstrap ready" "streamed bootstrap should print readiness"
assert_contains "$streamed_output" "Project root: $ROOT_DIR" "streamed bootstrap should print project root fallback"

interactive_streamed_output="$(ROOT_DIR="$ROOT_DIR" python3 <<'PY'
import os
import pty
import select
import time

root = os.environ["ROOT_DIR"]
prompt_markers = ["请选择一个选项", "Select an option"]
exit_markers = ["退出", "Exit"]

pid, fd = pty.fork()
if pid == 0:
    os.execlp("bash", "bash", "-lc", f"cd {root!r} && cat bootstrap/install.sh | bash")

buffer = bytearray()
sent_input = False
exit_status = None
deadline = time.time() + 12

while time.time() < deadline:
    ready, _, _ = select.select([fd], [], [], 0.2)
    if fd in ready:
        try:
            chunk = os.read(fd, 4096)
        except OSError:
            break
        if not chunk:
            break
        buffer.extend(chunk)
        text = buffer.decode("utf-8", "replace")
        if not sent_input and any(marker in text for marker in prompt_markers):
            os.write(fd, b"9\n")
            sent_input = True

    pid_result, status = os.waitpid(pid, os.WNOHANG)
    if pid_result == pid:
        exit_status = status
        break

if exit_status is None:
    _, exit_status = os.waitpid(pid, 0)

while True:
    ready, _, _ = select.select([fd], [], [], 0)
    if fd not in ready:
        break
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    buffer.extend(chunk)

text = buffer.decode("utf-8", "replace").replace("\r\n", "\n")
print(f"__STATUS__={exit_status}")
print(text)
PY
)"
assert_contains "$interactive_streamed_output" "__STATUS__=0" "streamed bootstrap should exit successfully after handling terminal input"
assert_contains_any "$interactive_streamed_output" "streamed bootstrap should render the interactive prompt inside a terminal" "请选择一个选项" "Select an option"
assert_contains_any "$interactive_streamed_output" "streamed bootstrap should reconnect stdin to the terminal and honor interactive input" "$(printf '请选择一个选项: 9\n退出')" "$(printf 'Select an option: 9\nExit')"

bash "$ROOT_DIR/deploy/publish.sh" >/dev/null

http_port="$(python3 <<'PY'
import socket
sock = socket.socket()
sock.bind(("127.0.0.1", 0))
print(sock.getsockname()[1])
sock.close()
PY
)"

server_log="$(mktemp)"
temp_home="$(mktemp -d)"

python3 -m http.server "$http_port" --bind 127.0.0.1 --directory "$ROOT_DIR/dist/codex-configurator-web" >"$server_log" 2>&1 &
server_pid=$!
sleep 1

remote_interactive_output="$(ROOT_DIR="$ROOT_DIR" HTTP_PORT="$http_port" TEMP_HOME="$temp_home" python3 <<'PY'
import os
import pty
import select
import time

root = os.environ["ROOT_DIR"]
port = os.environ["HTTP_PORT"]
temp_home = os.environ["TEMP_HOME"]
prompt_markers = ["请选择一个选项", "Select an option"]
exit_markers = ["退出", "Exit"]

env = os.environ.copy()
env["HOME"] = temp_home
env["CODEX_CONFIG_BASE_URL"] = f"http://127.0.0.1:{port}"
env["CODEX_CONFIG_INSTALL_ROOT"] = os.path.join(temp_home, ".codex-configurator-installer", "Codex Configurator")

pid, fd = pty.fork()
if pid == 0:
    os.execvpe(
        "bash",
        [
            "bash",
            "-lc",
            f"cd {root!r} && curl -fsSL http://127.0.0.1:{port}/install.sh | bash",
        ],
        env,
    )

buffer = bytearray()
sent_input = False
exit_status = None
deadline = time.time() + 20

while time.time() < deadline:
    ready, _, _ = select.select([fd], [], [], 0.2)
    if fd in ready:
        try:
            chunk = os.read(fd, 4096)
        except OSError:
            break
        if not chunk:
            break
        buffer.extend(chunk)
        text = buffer.decode("utf-8", "replace")
        if not sent_input and any(marker in text for marker in prompt_markers):
            os.write(fd, b"9\n")
            sent_input = True

    pid_result, status = os.waitpid(pid, os.WNOHANG)
    if pid_result == pid:
        exit_status = status
        break

if exit_status is None:
    _, exit_status = os.waitpid(pid, 0)

while True:
    ready, _, _ = select.select([fd], [], [], 0)
    if fd not in ready:
        break
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    buffer.extend(chunk)

text = buffer.decode("utf-8", "replace").replace("\r\n", "\n")
print(f"__STATUS__={exit_status}")
print(text)
PY
)"

assert_contains "$remote_interactive_output" "__STATUS__=0" "remote installer should exit successfully after handling menu input"
assert_contains "$remote_interactive_output" "Package source: http://127.0.0.1:$http_port/assets/codex-configurator.tar.gz" "remote installer should announce the package source"
assert_contains_any "$remote_interactive_output" "remote installer should keep the interactive menu attached to the terminal" "请选择一个选项" "Select an option"
assert_contains_any "$remote_interactive_output" "remote installer should honor menu input in curl-piped mode" "$(printf '请选择一个选项: 9\n退出')" "$(printf 'Select an option: 9\nExit')"

temp_root="$(mktemp -d)"
mkdir -p "$temp_root/tests/shell"
cp "$ROOT_DIR/tests/run.sh" "$temp_root/tests/run.sh"
chmod +x "$temp_root/tests/run.sh"

set +e
empty_run_output="$("$temp_root/tests/run.sh" 2>&1)"
empty_run_status=$?
set -e

[[ $empty_run_status -ne 0 ]] || fail "test runner should fail when no shell tests are present"
assert_contains "$empty_run_output" "No shell tests found" "test runner should explain empty shell test failure"

runner_root="$(mktemp -d)"
mkdir -p "$runner_root/bootstrap" "$runner_root/tests/shell" "$runner_root/tests/powershell"
cp "$ROOT_DIR/bootstrap/install.ps1" "$runner_root/bootstrap/install.ps1"
cp "$ROOT_DIR/tests/run.sh" "$runner_root/tests/run.sh"
cp "$ROOT_DIR/tests/powershell/test_bootstrap_stub.ps1" "$runner_root/tests/powershell/test_bootstrap_stub.ps1"
cat > "$runner_root/tests/shell/test_dummy.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "dummy shell test"
EOF
chmod +x "$runner_root/tests/run.sh" "$runner_root/tests/shell/test_dummy.sh"

set +e
runner_output="$(cd "$runner_root" && ./tests/run.sh 2>&1)"
runner_status=$?
set -e

[[ $runner_status -eq 0 ]] || fail "task 1 test runner should pass in the project scaffold"
if command -v pwsh >/dev/null 2>&1 || command -v powershell >/dev/null 2>&1; then
  assert_contains "$runner_output" "Running test_bootstrap_stub.ps1" "test runner should execute PowerShell smoke tests when available"
else
  assert_contains "$runner_output" "Skipping PowerShell smoke tests" "test runner should explain when PowerShell smoke tests are skipped"
fi
