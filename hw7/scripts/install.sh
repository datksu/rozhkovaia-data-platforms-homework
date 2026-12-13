#!/usr/bin/env bash
set -euo pipefail
APP="${HW7_APP:-$HOME/hw7-superset}"
umask 077
mkdir -p "$APP/bin" "$APP/runtime"
chmod 700 "$APP/runtime"
cd "$APP"
if [[ ! -x .venv/bin/superset ]]; then
    if [[ ! -x bin/uv ]]; then
        curl -LsSf https://astral.sh/uv/install.sh | env UV_UNMANAGED_INSTALL="$APP/bin" sh
    fi
    bin/uv python install 3.11
    bin/uv venv --python 3.11 .venv
    UV_CONCURRENT_BUILDS=1 bin/uv pip install 'apache-superset==6.0.0' psycopg2-binary gunicorn rich
fi
[[ -s runtime/secret_key ]] || openssl rand -hex 48 > runtime/secret_key
if [[ ! -f superset_config.py ]]; then
cat > superset_config.py <<'PY'
from pathlib import Path
BASE = Path(__file__).resolve().parent
SECRET_KEY = (BASE / "runtime/secret_key").read_text().strip()
SQLALCHEMY_DATABASE_URI = f"sqlite:///{BASE / 'runtime/superset.db'}"
WTF_CSRF_ENABLED = True
PY
fi
if [[ ! -f env.sh ]]; then
cat > env.sh <<'ENV'
export SUPERSET_CONFIG_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/superset_config.py"
export FLASK_APP=superset
source "$(dirname "$SUPERSET_CONFIG_PATH")/.venv/bin/activate"
ENV
fi
source env.sh
superset db upgrade
if ! python - <<'PY'
import sqlite3
with sqlite3.connect("runtime/superset.db") as db:
    exists = db.execute("SELECT COUNT(*) FROM ab_user WHERE username = ?", ("user_kprozhkovaia",)).fetchone()[0]
raise SystemExit(0 if exists else 1)
PY
then
    superset fab create-admin --username user_kprozhkovaia --firstname Kseniia --lastname Rozhkovaia --email kprozhkovaia@edu.hse.ru
fi
superset init
