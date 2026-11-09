#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOST="${HW5_HOST:-team-17-nn}"
KEY="${HW5_SSH_KEY:-$HOME/.ssh/team_internal}"
REMOTE=/home/team/hw5-stage
AIRFLOW_HOME=/home/hadoop/airflow-hw5
[[ -f "$KEY" ]] || { echo "Missing key: $KEY" >&2; exit 1; }
ssh -i "$KEY" -o BatchMode=yes "team@$HOST" "mkdir -p '$REMOTE'"
scp -i "$KEY" -q -r "$ROOT/dags" "$ROOT/scripts" "$ROOT/spark" "$ROOT/sql" "team@$HOST:$REMOTE/"
ssh -i "$KEY" -o BatchMode=yes "team@$HOST" bash -s <<'REMOTE_SCRIPT'
set -euo pipefail
BASE=/home/hadoop/airflow-hw5
STAGE=/home/team/hw5-stage
sudo -u hadoop test -x /home/hadoop/hw5-airflow-venv/bin/airflow || {
    echo 'Airflow venv absent. Follow the README setup instructions first.' >&2; exit 1;
}
sudo install -d -o hadoop -g hadoop -m 755 "$BASE/dags" "$BASE/hw5/scripts" "$BASE/hw5/spark" "$BASE/hw5/sql" "$BASE/hw5/logs"
sudo install -o hadoop -g hadoop -m 644 "$STAGE/dags/hw5_spark_yarn_pipeline.py" "$BASE/dags/"
sudo install -o hadoop -g hadoop -m 644 "$STAGE/spark/transform.scala" "$BASE/hw5/spark/"
sudo install -o hadoop -g hadoop -m 644 "$STAGE/spark/transform_job.scala" "$BASE/hw5/spark/"
sudo install -o hadoop -g hadoop -m 644 "$STAGE/sql/register_hive.sql" "$BASE/hw5/sql/"
for file in "$STAGE"/scripts/*.sh; do
    sudo install -o hadoop -g hadoop -m 755 "$file" "$BASE/hw5/scripts/"
done
sudo -u hadoop bash "$BASE/hw5/scripts/build_spark.sh"

sudo -u hadoop python3 -m py_compile "$BASE/dags/hw5_spark_yarn_pipeline.py"
sudo -u hadoop env AIRFLOW_HOME="$BASE" AIRFLOW__CORE__LOAD_EXAMPLES=False \
  /home/hadoop/hw5-airflow-venv/bin/airflow dags list --output table | grep 'hw5_spark_yarn_pipeline'
echo 'HW5 DAG installed. Refresh Airflow UI, unpause and trigger the DAG.'
REMOTE_SCRIPT
