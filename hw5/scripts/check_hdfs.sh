#!/usr/bin/env bash
set -euo pipefail
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export HADOOP_HOME=/opt/hadoop
export HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
HDFS=/opt/hadoop/bin/hdfs
INPUT=/user/hive/warehouse/hw3_events
"$HDFS" dfs -test -d "$INPUT"
for dt in 2026-10-20 2026-10-21 2026-10-22; do
  "$HDFS" dfs -test -d "$INPUT/dt=$dt"
  "$HDFS" dfs -ls "$INPUT/dt=$dt" | grep -q '\.csv$'
done
echo 'HW5: input HDFS data and all 3 HW3 partitions present'
