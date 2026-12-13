#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
APP="${HW7_APP:-$HOME/hw7-superset}"
mkdir -p dashboard results sql
"$APP/.venv/bin/python" scripts/assets.py capture "$@"
"$APP/.venv/bin/python" scripts/check_data.py
echo 'HW7_CAPTURE_OK'
