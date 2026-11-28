# HW6 — Data Loading into Apache Cloudberry

Individual assignment, team 17. Object name prefix: `team17_kprozhkovaia`.

## Environment

Apache Cloudberry 2.2.0 (psql 14.10), coordinator `team-05-nn`, and two active segments (`team-05-00`, `team-05-01`, content IDs 0 and 1). The data loading server is `team-05-en`; gpfdist listens on port 8081 and serves files from `/srv/gpfdist`. The database is `idp`, and both the database user and schema are `team17`. No database cluster deployment is required.

## Execution

On the local machine, from the directory containing `hw6/`:

```bash
scp -r hw6 team17@171.22.73.82:~/
ssh team17@171.22.73.82
```

On `team-05-en`:

```bash
cd ~/hw6
bash run.sh
```

If psql cannot locate the coordinator:

```bash
source /usr/cloudberry-db/cloudberry-env.sh
PGHOST=team-05-nn bash run.sh
```

The script verifies the database user and database, copies the source CSV exclusively to `/srv/gpfdist/team17/team17_kprozhkovaia_taxi.csv`, validates its contents, and executes the SQL scripts sequentially within a single transaction with `ON_ERROR_STOP=1`. If an error occurs, the transaction is rolled back and the temporary CSV created by the current run is removed. After successful completion, only the two internal tables remain. The execution log is saved to `results/run.log`; the success marker is `HW6_SUCCESS`.

The script does not overwrite existing target tables or the temporary file. To intentionally rerun the pipeline after successful completion, manually drop only your own output tables first (this deletes the results of the previous load):

```sql
DROP TABLE team17.team17_kprozhkovaia_daily;
DROP TABLE team17.team17_kprozhkovaia_taxi;
```

Do not delete the shared CSV or modify other schemas. Do not run multiple instances of the script concurrently.

## Pipeline Steps

| File | Purpose |
|---|---|
| `check_csv.py` | Validate the header, record count, missing values, dates, and revenue checksum |
| `sql/01_external.sql` | Create the external table `team17_kprozhkovaia_ext` via gpfdist and verify that the data can be read |
| `sql/02_load.sql` | Create the internal table `team17_kprozhkovaia_taxi`, load data using INSERT SELECT, and validate the row count and total amount |
| `sql/03_distribution.sql` | Calculate the number and percentage of rows on each segment and verify that the skew ratio is ≤ 2 |
| `sql/04_analytics.sql` | Daily analytics, top pickup zones with a JOIN to `public.taxi_zones`, JOIN coverage validation, and trips by hour |
| `sql/05_daily.sql` | CTAS: create `team17_kprozhkovaia_daily` with the trip count, revenue in USD, and average trip distance by date |
| `sql/06_validate_cleanup.sql` | Validate the data mart totals, run ANALYZE, measure data size across segments via gp_toolkit, and execute DROP EXTERNAL TABLE |
| `run.sh` | Automated execution, temporary CSV removal, and logging |

## Distribution Key Selection

The internal table is distributed by `pickup_at` (`DISTRIBUTED BY (pickup_at)`). The 100,000 source records contain 63,586 distinct pickup timestamps and no missing values in this column. High cardinality reduces the risk of data skew compared with `pickup_day` (6 distinct values), `pickup_zone_id` (226), and `vendor_id` (2). Distribution by `pickup_zone_id` could facilitate the join with the lookup table, which is distributed by `location_id`, but balancing the data across segments was prioritized. Distribution balance is verified directly using `MAX(n) / MIN(n)`, where `n` is the row count on segments 0 and 1. The small daily data mart uses `pickup_day` as its distribution key.

## Preliminary Data Analysis (2026-11-28)

- Source CSV size: 7 063 247 bytes; 100 001 physical lines including the header; 100 000 records.
- 8 columns, with no missing values detected; `passenger_count` contains values such as `1.0`, so the NUMERIC type is used.
- Total `amount_cents`: 300 438 042 cents (3 004 380.42 USD). This is the sum of the source field, not an estimate of net profit.
- Lookup table `public.taxi_zones`: 265 rows, 265 distinct `location_id` values, and 0 NULL values in the key.
- The source data contain 13 records outside January 2024. These records are retained in the main table and the data mart to ensure complete consistency with the CSV. The pickup zone and hourly analyses are restricted to January 2024.

| Date | Rows |
|---|---:|
| 2002-12-31 | 2 |
| 2009-01-01 | 1 |
| 2023-12-31 | 10 |
| 2024-01-01 | 70495 |
| 2024-01-02 | 29491 |
| 2024-01-03 | 1 |

## Execution Results and Validation (2026-11-28)

The full execution of `bash run.sh` on `team-05-en` completed with the `HW6_SUCCESS` marker. The SQL pipeline was successfully executed within a single transaction. All results below are taken from the actual script output.

| Validation | Actual result |
|---|---:|
| User / database / schema | `team17` / `idp` / `team17` |
| CSV records (excluding header) | 100 000 |
| External table row count | 100 000 |
| Internal table row count | 100 000 |
| Total `amount_cents` in the CSV and both tables | 300 438 042 |
| Distinct `pickup_at` values | 63 586 |
| Rows on segment 0 | 50 357 (50.357%) |
| Rows on segment 1 | 49 643 (49.643%) |
| Skew ratio | 1.0144 (≤ 2) |
| Matched rows in the JOIN | 100 000 |
| Unmatched rows | 0 |
| Dates in the data mart | 6 |
| Total trip count in the data mart | 100 000 |
| Total revenue in the data mart | 3 004 380.42 USD |
| ANALYZE | Completed for both internal tables |
| External table | Dropped (`external_table_removed = t`) |
| Temporary CSV | Removed |

Data distribution was verified using the following query:

```sql
SELECT gp_segment_id, COUNT(*) AS row_count
FROM team17.team17_kprozhkovaia_taxi
GROUP BY gp_segment_id
ORDER BY gp_segment_id;
```

The ratio of the maximum to the minimum row count is 50357 / 49643 ≈ 1.0144. The difference is 714 rows, indicating an almost uniform distribution. Both segments contain data.

### Data Size

Table sizes were obtained using `gp_toolkit.gp_size_of_table_disk` (the combined size of data, TOAST, and auxiliary objects). These figures refer to the two tables created for this assignment, not the entire shared `idp` database.

| Object | Bytes | MiB |
|---|---:|---:|
| Source CSV | 7 063 247 | 6.74 |
| `team17_kprozhkovaia_taxi` | 8 552 448 | 8.16 |
| `team17_kprozhkovaia_daily` | 163 840 | 0.16 |
| Total in the database | 8 716 288 | 8.31 |

The total size is well below the recommended 500 MB and the maximum limit of 1 GB.

### Analytical Query 1: Trips by Day and Daily Data Mart

| Date | Trips | Revenue, USD | Average trip distance | Average trip amount, USD |
|---|---:|---:|---:|---:|
| 2002-12-31 | 2 | 0.00 | 0.630 | 0.00 |
| 2009-01-01 | 1 | 9.40 | 0.460 | 9.40 |
| 2023-12-31 | 10 | 224.62 | 2.601 | 22.46 |
| 2024-01-01 | 70 495 | 2 142 721.65 | 4.227 | 30.40 |
| 2024-01-02 | 29 491 | 861 406.75 | 4.152 | 29.21 |
| 2024-01-03 | 1 | 18.00 | 1.410 | 18.00 |
| Total | 100 000 | 3 004 380.42 | — | — |

January 1, 2024 accounts for the largest number of trips in the sample (70 495). The daily data mart was created using CTAS with `GROUP BY pickup_day` and contains six dates, including three outside January 2024. The total trip count and revenue match the source data. The distances shown above are rounded for presentation only; the data mart stores the result of `AVG(trip_distance)` without this rounding.

### Analytical Query 2: Top 10 Pickup Zones (JOIN)

The data are filtered to January 2024 and joined with the `public.taxi_zones` lookup table using `pickup_zone_id = location_id`.

| ID | Borough | Zone | Trips | Revenue, USD | Average trip distance |
|---:|---|---|---:|---:|---:|
| 132 | Queens | JFK Airport | 8035 | 620416.07 | 15.640 |
| 186 | Manhattan | Penn Station/Madison Sq West | 4302 | 102142.93 | 2.600 |
| 161 | Manhattan | Midtown Center | 4072 | 103189.37 | 3.108 |
| 138 | Queens | LaGuardia Airport | 3878 | 238060.16 | 9.461 |
| 237 | Manhattan | Upper East Side South | 3360 | 63214.83 | 2.164 |
| 162 | Manhattan | Midtown East | 3345 | 79597.89 | 2.745 |
| 48 | Manhattan | Clinton East | 3104 | 79110.28 | 3.147 |
| 236 | Manhattan | Upper East Side North | 3092 | 61025.26 | 2.115 |
| 230 | Manhattan | Times Sq/Theatre District | 3057 | 99239.31 | 4.544 |
| 170 | Manhattan | Murray Hill | 2943 | 69148.65 | 2.681 |

JFK Airport ranks first among pickup zones by trip count. JFK and LaGuardia have longer average trip distances than the other zones in the top 10. An additional JOIN coverage check across all source dates confirmed 100 000 matched records and no unmatched records.

### Analytical Query 3: Trips by Pickup Hour

The data are filtered to January 2024.

| Hour | Trips | Revenue, USD |
|---:|---:|---:|
| 00 | 6461 | 183096.58 |
| 01 | 6160 | 164619.64 |
| 02 | 5724 | 151186.67 |
| 03 | 4162 | 110833.64 |
| 04 | 2374 | 66176.15 |
| 05 | 1666 | 58387.85 |
| 06 | 2220 | 80819.82 |
| 07 | 3609 | 121684.48 |
| 08 | 4422 | 135254.29 |
| 09 | 5158 | 152539.21 |
| 10 | 6103 | 177706.11 |
| 11 | 7006 | 191713.68 |
| 12 | 7708 | 216602.92 |
| 13 | 6327 | 181359.49 |
| 14 | 3827 | 118056.82 |
| 15 | 3970 | 125852.29 |
| 16 | 4149 | 135526.82 |
| 17 | 3663 | 113704.87 |
| 18 | 3481 | 108007.52 |
| 19 | 3180 | 102771.84 |
| 20 | 2742 | 90195.38 |
| 21 | 2315 | 76370.47 |
| 22 | 2103 | 80945.42 |
| 23 | 1457 | 60734.44 |

The highest trip count is observed between 12:00 and 12:59 (7 708), and the lowest between 23:00 and 23:59 (1 457). Activity is also relatively high during the first few hours of the day. The sample consists almost entirely of trips on January 1–2, so the results cannot be interpreted as a typical hourly pattern for the entire month.

### Final State and Cleanup

Two internal tables remain in the `team17` schema: `team17_kprozhkovaia_taxi` and `team17_kprozhkovaia_daily`. Both tables have been analyzed using `ANALYZE`. The external table was removed using `DROP EXTERNAL TABLE` (Cloudberry reports `DROP FOREIGN TABLE`), and the script subsequently confirmed its absence. The temporary CSV was removed from the team directory; the shared source file was not modified.

To verify the results without reloading the data, run the following commands on `team-05-en`:

```bash
psql -U team17 -d idp -c 'SELECT COUNT(*) FROM team17.team17_kprozhkovaia_taxi;'
psql -U team17 -d idp -c 'SELECT gp_segment_id, COUNT(*) FROM team17.team17_kprozhkovaia_taxi GROUP BY gp_segment_id ORDER BY gp_segment_id;'
psql -U team17 -d idp -c 'SELECT * FROM team17.team17_kprozhkovaia_daily ORDER BY pickup_day;'
psql -U team17 -d idp -c "SELECT to_regclass('team17.team17_kprozhkovaia_ext') IS NULL AS external_table_removed;"
test ! -e /srv/gpfdist/team17/team17_kprozhkovaia_taxi.csv && echo 'CSV removed'
```

## Documentation

- https://cloudberry.apache.org/docs/data-loading/load-data-using-gpfdist/
- https://cloudberry.apache.org/docs/sql-stmts/create-external-table/
- https://cloudberry.apache.org/docs/sql-stmts/create-table-as/
- https://cloudberry.apache.org/docs/sys-catalogs/gp_toolkit/
