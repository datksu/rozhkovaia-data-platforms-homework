CREATE EXTERNAL TABLE IF NOT EXISTS hw5_events_agg (
    event_count BIGINT,
    total_value DOUBLE,
    avg_value DOUBLE
)
PARTITIONED BY (dt STRING)
STORED AS PARQUET
LOCATION 'hdfs://team-17-nn:9000/user/hive/warehouse/hw5_events_agg';

MSCK REPAIR TABLE hw5_events_agg;
SHOW PARTITIONS hw5_events_agg;
SELECT * FROM hw5_events_agg;
