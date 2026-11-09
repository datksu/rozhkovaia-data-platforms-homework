#!/usr/bin/env bash
set -euo pipefail

export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export HADOOP_HOME=/opt/hadoop
export HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
export YARN_CONF_DIR=/opt/hadoop/etc/hadoop
export SPARK_HOME=/opt/spark
export SPARK_DIST_CLASSPATH="$(/opt/hadoop/bin/hadoop classpath)"

ROOT=/home/hadoop/airflow-hw5/hw5
mkdir -p "$ROOT/logs"

/opt/spark/bin/spark-submit \
  --master yarn \
  --deploy-mode cluster \
  --class HW5Job \
  --name HW5Pipeline \
  --driver-memory 768m \
  --executor-memory 768m \
  --executor-cores 1 \
  --num-executors 1 \
  --conf spark.yarn.maxAppAttempts=1 \
  --conf spark.yarn.submit.waitAppCompletion=true \
  "$ROOT/spark/hw5-job.jar" \
  2>&1 | tee "$ROOT/logs/spark.log"

/opt/hadoop/bin/hdfs dfs -test -e \
  /user/hive/warehouse/hw5_events_agg/_SUCCESS

echo "HW5: Spark transformation completed"
