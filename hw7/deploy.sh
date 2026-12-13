#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
APP="${HW7_APP:-$HOME/hw7-superset}"
test -f dashboard/dashboard.zip || { echo "Missing captured dashboard ZIP." >&2; exit 1; }
bash scripts/install.sh
bash scripts/start.sh
"$APP/.venv/bin/python" scripts/assets.py restore
"$APP/.venv/bin/python" scripts/check_data.py
