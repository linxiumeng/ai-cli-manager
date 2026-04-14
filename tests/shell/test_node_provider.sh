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

fake_bin="$temp_root/bin"
mkdir -p "$fake_bin"
cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf '200 0.123'
EOF
chmod +x "$fake_bin/curl"
PATH="$fake_bin:$PATH"

endpoint_result="$(test_endpoint "Primary Node" "https://example-primary.invalid" "/health" "" "10")"
assert_eq "Primary Node|https://example-primary.invalid|1|10|123" "$endpoint_result" "test_endpoint should return deterministic result rows"

sorted_output="$(printf '%s\n' \
  'zeta|https://zeta.invalid|0|90|10' \
  'alpha|https://alpha.invalid|1|20|50' \
  'beta|https://beta.invalid|1|20|40' \
  'gamma|https://gamma.invalid|1|10|5' | sort_endpoint_results)"
assert_eq $'beta|https://beta.invalid|1|20|40\nalpha|https://alpha.invalid|1|20|50\ngamma|https://gamma.invalid|1|10|5\nzeta|https://zeta.invalid|0|90|10' "$sorted_output" "sort_endpoint_results should rank by availability, priority, latency, then name"
