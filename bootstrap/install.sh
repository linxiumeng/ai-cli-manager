#!/usr/bin/env bash
set -euo pipefail

script_path="${BASH_SOURCE[0]-}"
if [[ -n "$script_path" && -f "$script_path" ]]; then
  script_dir="$(cd "$(dirname "$script_path")" && pwd)"
  project_root="$(cd "$script_dir/.." && pwd)"
else
  project_root="$(pwd)"
fi

echo "Bootstrap ready"
echo "Project root: $project_root"
