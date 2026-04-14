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

main_script="$project_root/scripts/main.sh"
if [[ ! -f "$main_script" ]]; then
  echo "Main runner not found: $main_script" >&2
  exit 1
fi

bash "$main_script"
