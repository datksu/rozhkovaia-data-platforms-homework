#!/usr/bin/env bash
set -euo pipefail
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export HADOOP_HOME=/opt/hadoop
export HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
export HIVE_HOME=/opt/hive
/opt/hive/bin/beeline \
  -u 'jdbc:hive2://team-17-nn:10000/default' \
  -n hadoop \
  -f /home/hadoop/airflow-hw5/hw5/sql/register_hive.sql
echo 'HW5: external Hive table registered'
