#!/usr/bin/env bash
set -eo pipefail
APP="${HW7_APP:-$HOME/hw7-superset}"
PORT="${HW7_PORT:-18117}"
cd "$APP"
source env.sh
if curl -fsS --max-time 3 "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
    echo "Superset already responds on port $PORT"
    exit 0
fi
if ss -ltn | awk '{print $4}' | grep -Eq ":$PORT$"; then
    echo "Port $PORT is occupied; refusing to start another service" >&2
    exit 1
fi
gunicorn --daemon --pid "$APP/runtime/gunicorn.pid" --bind "127.0.0.1:$PORT" \
    --workers 1 --threads 2 --timeout 120 --access-logfile "$APP/runtime/access.log" \
    --error-logfile "$APP/runtime/error.log" 'superset.app:create_app()'
for i in {1..30}; do
    if curl -fsS --max-time 3 "http://127.0.0.1:$PORT/health"; then echo; exit 0; fi
    sleep 2
done
echo "Health check failed. See $APP/runtime/error.log" >&2
exit 1
