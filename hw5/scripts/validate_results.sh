#!/usr/bin/env bash
set -euo pipefail
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export HADOOP_HOME=/opt/hadoop
export HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
export HIVE_HOME=/opt/hive
HDFS=/opt/hadoop/bin/hdfs
ROOT=/home/hadoop/airflow-hw5/hw5
LOCATION=/user/hive/warehouse/hw5_events_agg
for dt in 2026-10-20 2026-10-21 2026-10-22; do
  "$HDFS" dfs -test -d "$LOCATION/dt=$dt"
  "$HDFS" dfs -ls "$LOCATION/dt=$dt" | grep -q '\.parquet$'
done
mkdir -p "$ROOT/logs"
/opt/hive/bin/beeline --silent=true --showHeader=false --outputformat=tsv2 \
  -u 'jdbc:hive2://team-17-nn:10000/default' -n hadoop \
  -e 'SELECT dt, event_count, total_value, avg_value FROM hw5_events_agg;' \
  > "$ROOT/logs/hive_results.tsv"
python3 - "$ROOT/logs/hive_results.tsv" <<'PY'
from pathlib import Path
import sys
expected = {
    '2026-10-20': (2, 3.5, 1.75),
    '2026-10-21': (2, 18.5, 9.25),
    '2026-10-22': (2, 21.5, 10.75),
}
actual = {}
for line in Path(sys.argv[1]).read_text().splitlines():
    fields = [part.strip() for part in line.split('\t')]
    if len(fields) == 4 and fields[0] in expected:
        actual[fields[0]] = (int(fields[1]), float(fields[2]), float(fields[3]))
if actual != expected:
    raise SystemExit(f'Unexpected Hive results: {actual!r}; expected {expected!r}')
print('HW5: Hive returned 3 correct aggregate rows, all HDFS partitions present')
PY
