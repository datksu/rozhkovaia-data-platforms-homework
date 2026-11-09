#!/usr/bin/env bash
set -euo pipefail

ROOT=/home/hadoop/airflow-hw5/hw5
cd "$ROOT"
JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

mkdir -p "$ROOT/spark/classes"
find "$ROOT/spark/classes" -type f -delete

"$JAVA_HOME/bin/java" -Xmx512m \
  -cp "/opt/spark/jars/*" \
  scala.tools.nsc.Main \
  -usejavacp \
  -d "$ROOT/spark/classes" \
  "$ROOT/spark/transform_job.scala"

"$JAVA_HOME/bin/jar" cf "$ROOT/spark/hw5-job.jar" \
  -C "$ROOT/spark/classes" .

echo "HW5: JAR built successfully"
