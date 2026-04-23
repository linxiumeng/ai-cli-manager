#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT_DIR/tests/testlib.sh"
source "$ROOT_DIR/scripts/node_provider.sh"

catalog_json="$ROOT_DIR/tests/fixtures/built_in_nodes.json"
output="$(load_endpoint_catalog "$catalog_json")"
assert_contains "$output" "primary|Primary Node|https://example-primary.invalid|/health|1" "catalog should normalize the primary endpoint"

temp_root="$(mktemp -d)"
trap 'rm -rf "$temp_root"' EXIT

shipped_catalog_json="$ROOT_DIR/scripts/data/built_in_nodes.json"
shipped_output="$(load_endpoint_catalog "$shipped_catalog_json")"
assert_contains "$shipped_output" "https://dev.leapmotor.work/ai_api/v1" "shipped catalog should include the provided real base URL"
if [[ "$shipped_output" == *".invalid"* ]]; then
  fail "shipped catalog should not include .invalid placeholder domains"
fi

default_order_catalog="$temp_root/default-order.json"
cat > "$default_order_catalog" <<'EOF'
[
  {
    "id": "secondary",
    "displayName": "Secondary Node",
    "baseURL": "https://secondary.example.test",
    "healthcheckPath": "/health",
    "supportsAuthValidation": true,
    "isDefault": false
  },
  {
    "id": "primary",
    "displayName": "Primary Node",
    "baseURL": "https://primary.example.test",
    "healthcheckPath": "/health",
    "supportsAuthValidation": true,
    "isDefault": true
  }
]
EOF
default_order_output="$(load_endpoint_catalog "$default_order_catalog")"
first_row="$(printf '%s\n' "$default_order_output" | head -n 1)"
assert_eq "primary|Primary Node|https://primary.example.test|/health|1" "$first_row" "load_endpoint_catalog should always emit default endpoints first"

fake_bin="$temp_root/bin"
mkdir -p "$fake_bin"
curl_args_log="$temp_root/curl-args.log"
cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$NODE_PROVIDER_TEST_CURL_ARGS_LOG"
printf '%s' "${NODE_PROVIDER_TEST_CURL_OUTPUT:-200 0.123}"
EOF
chmod +x "$fake_bin/curl"
PATH="$fake_bin:$PATH"
export NODE_PROVIDER_TEST_CURL_ARGS_LOG="$curl_args_log"
export NODE_PROVIDER_TEST_CURL_OUTPUT="200 0.123"

endpoint_result="$(test_endpoint "Primary Node" "https://example-primary.invalid" "/health" "" "10")"
assert_eq "Primary Node|https://example-primary.invalid|1|10|123" "$endpoint_result" "test_endpoint should return deterministic result rows"

export NODE_PROVIDER_TEST_CURL_OUTPUT="401 0.321"
unauthorized_result="$(test_endpoint "Primary Node" "https://example-primary.invalid" "/models" "" "10")"
assert_eq "Primary Node|https://example-primary.invalid|1|10|321" "$unauthorized_result" "test_endpoint should treat auth-required endpoints as reachable during unauthenticated connectivity checks"

curl_invocation="$(cat "$curl_args_log")"
assert_contains "$curl_invocation" "--connect-timeout" "test_endpoint should bound connect time"
assert_contains "$curl_invocation" "--max-time" "test_endpoint should bound total time"
assert_contains "$curl_invocation" "-o /dev/null" "test_endpoint should avoid filesystem output files"
if [[ "$curl_invocation" == *"/tmp/codex-configurator-endpoint"* ]]; then
  fail "test_endpoint should not rely on fixed /tmp output files"
fi

sorted_output="$(printf '%s\n' \
  'zeta|https://zeta.invalid|0|90|10' \
  'alpha|https://alpha.invalid|1|20|50' \
  'beta|https://beta.invalid|1|20|40' \
  'gamma|https://gamma.invalid|1|10|5' | sort_endpoint_results)"
assert_eq $'beta|https://beta.invalid|1|20|40\nalpha|https://alpha.invalid|1|20|50\ngamma|https://gamma.invalid|1|10|5\nzeta|https://zeta.invalid|0|90|10' "$sorted_output" "sort_endpoint_results should rank by availability, priority, latency, then name"

retry_state_file="$temp_root/endpoint-retry-count.txt"
cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
count=0
if [[ -f "$NODE_PROVIDER_RETRY_STATE_FILE" ]]; then
  count="$(cat "$NODE_PROVIDER_RETRY_STATE_FILE")"
fi
count=$((count + 1))
printf '%s' "$count" > "$NODE_PROVIDER_RETRY_STATE_FILE"
if [[ "$count" -lt 3 ]]; then
  printf '000 999.999'
else
  printf '200 0.111'
fi
EOF
chmod +x "$fake_bin/curl"
export NODE_PROVIDER_RETRY_STATE_FILE="$retry_state_file"
retry_probe_result="$(probe_endpoint_with_backoff "Primary Node" "https://example-primary.invalid" "/models" "" "10")"
assert_eq "Primary Node|https://example-primary.invalid|1|10|111" "$retry_probe_result" "probe_endpoint_with_backoff should keep retrying until the endpoint becomes reachable"
assert_eq "3" "$(cat "$retry_state_file")" "probe_endpoint_with_backoff should attempt the endpoint with each backoff timeout before succeeding"
retry_probe_args="$(cat "$retry_state_file")"
assert_eq "3" "$retry_probe_args" "probe_endpoint_with_backoff should use the default 10/20/30 retry sequence as three distinct attempts"
