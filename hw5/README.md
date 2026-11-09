# HW5 — Airflow orchestrates Spark on YARN and Hive

The DAG `hw5_spark_yarn_pipeline` uses the existing HDFS (HW1), YARN (HW2), Hive (HW3) and Spark (HW4) infrastructure without reinstalling them. Apache Airflow **2.10.3** runs as the Linux user `hadoop` on `team-17-nn`.

## Architecture

`check_hdfs_input` -> `spark_transform_yarn` -> `register_hive_table` -> `validate_results`

1. Check the three HW3 HDFS input partitions at `/user/hive/warehouse/hw3_events`.
2. Run Apache Spark 3.5.3 on YARN (client deployment, 1 executor) using the `without-hadoop` distribution and installed Hadoop classpath; read the HW3 CSVs, cast data types, validate records, aggregate by date, and write Parquet with `partitionBy("dt")` to `/user/hive/warehouse/hw5_events_agg`.
3. Register a separate **external Hive table** `default.hw5_events_agg` with `CREATE EXTERNAL TABLE` and `MSCK REPAIR TABLE` through Beeline.
4. Verify all three Parquet partition directories and the exact data queried using the standard Hive client.

This workflow does not modify HW1–HW4 inputs or output tables. Reruns overwrite only HW5's Parquet output and repair its external Hive table partitions. No additional `pyspark` pip package or Spark Airflow provider is necessary because a BashOperator launches the existing Spark Scala shell via YARN. Spark 3.5 and Hive 4.1 have different Metastore version dependencies, so the external-table registration is performed by Beeline rather than Spark `saveAsTable`.

## Prerequisites

- SSH key on edge `team-17-en`: `~/.ssh/team_internal`.
- NameNode `team-17-nn`, Java 17 at `/usr/lib/jvm/java-17-openjdk-amd64`, Hadoop at `/opt/hadoop`, Spark at `/opt/spark`, Hive at `/opt/hive`.
- HDFS, YARN, Hive Metastore, HiveServer2 are running; source HDFS input has six rows in three partitions.
- Airflow 2.10.3 virtual environment at `/home/hadoop/hw5-airflow-venv`, Airflow home `/home/hadoop/airflow-hw5`.

### Installing Airflow if not already present

On `team-17-nn`, as user `team`, install the Python venv package (only if absent):

```bash
sudo apt-get install -y python3.12-venv
sudo -iu hadoop
python3 -m venv /home/hadoop/hw5-airflow-venv
source /home/hadoop/hw5-airflow-venv/bin/activate
export AIRFLOW_HOME=/home/hadoop/airflow-hw5
export AIRFLOW_VERSION=2.10.3 PYTHON_VERSION=3.12
pip install "apache-airflow==${AIRFLOW_VERSION}" \
  --constraint "https://raw.githubusercontent.com/apache/airflow/constraints-${AIRFLOW_VERSION}/constraints-${PYTHON_VERSION}.txt"
```

Start Airflow in the same `hadoop` shell (or another service-managed terminal):

```bash
export AIRFLOW_HOME=/home/hadoop/airflow-hw5
export AIRFLOW__CORE__LOAD_EXAMPLES=False
airflow standalone
```

This starts the standalone scheduler/webserver in the foreground. User/password is created by Airflow; do **not** commit it. Keep the session running. The default SQLite metadata DB and SequentialExecutor are for coursework/development only.

On the Mac, open an SSH tunnel to the Airflow web UI:

```bash
ssh -N -L 8080:team-17-nn:8080 team@178.236.27.243
```

Open `http://localhost:8080`.

## Deploy the DAG

From the root of the Git repository on **edge** `team-17-en`:

```bash
./hw5/deploy.sh
```

The script copies the DAG, Scala program, SQL and job scripts from edge to NameNode, installs files under `/home/hadoop/airflow-hw5/` with correct permissions, and verifies that the Airflow CLI discovers the DAG. It does **not** restart any Hadoop/YARN/Hive daemons and does not overwrite the Airflow database. Refresh the UI, unpause `hw5_spark_yarn_pipeline` if paused, and use Trigger DAG. Wait until all four tasks show success (green).

## Expected output

| dt | event_count | total_value | avg_value |
|---|---:|---:|---:|
| 2026-10-20 | 2 | 3.5 | 1.75 |
| 2026-10-21 | 2 | 18.5 | 9.25 |
| 2026-10-22 | 2 | 21.5 | 10.75 |

To manually inspect the result from NameNode:

```bash
sudo -u hadoop /opt/hadoop/bin/hdfs dfs -ls -R /user/hive/warehouse/hw5_events_agg
sudo -u hadoop env JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 HADOOP_HOME=/opt/hadoop HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop HIVE_HOME=/opt/hive \
  /opt/hive/bin/beeline -u 'jdbc:hive2://team-17-nn:10000/default' -n hadoop \
  -e 'SHOW PARTITIONS hw5_events_agg; SELECT * FROM hw5_events_agg;'
```

## Files

```text
hw5/
├── README.md
├── deploy.sh
├── dags/hw5_spark_yarn_pipeline.py
├── scripts/check_hdfs.sh
├── scripts/run_spark.sh
├── scripts/register_hive.sh
├── scripts/validate_results.sh
├── spark/transform.scala
└── sql/register_hive.sql
```

The setup assumes a course-only cluster. The DAG is triggered manually (`schedule=None`) to avoid unrequested automatic Spark jobs.
