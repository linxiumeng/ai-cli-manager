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
