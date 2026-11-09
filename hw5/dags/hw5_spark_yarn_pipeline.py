"""HW5: orchestrate HDFS -> Spark on YARN -> external Hive table."""
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator

SCRIPTS = "/home/hadoop/airflow-hw5/hw5/scripts"

with DAG(
    dag_id="hw5_spark_yarn_pipeline",
    description="Spark on YARN processes HW3 HDFS data and registers a Hive table",
    start_date=datetime(2026, 11, 1),
    schedule=None,
    catchup=False,
    max_active_runs=1,
    default_args={"owner": "hadoop", "retries": 0},
    tags=["hw5", "spark", "yarn", "hive"],
) as dag:
    check_hdfs_input = BashOperator(
        task_id="check_hdfs_input",
        bash_command=f"bash {SCRIPTS}/check_hdfs.sh ",
    )
    spark_transform_yarn = BashOperator(
        task_id="spark_transform_yarn",
        bash_command=f"bash {SCRIPTS}/run_spark.sh ",
        execution_timeout=timedelta(minutes=30),
    )
    register_hive_table = BashOperator(
        task_id="register_hive_table",
        bash_command=f"bash {SCRIPTS}/register_hive.sh ",
    )
    validate_results = BashOperator(
        task_id="validate_results",
        bash_command=f"bash {SCRIPTS}/validate_results.sh ",
    )

    check_hdfs_input >> spark_transform_yarn >> register_hive_table >> validate_results
