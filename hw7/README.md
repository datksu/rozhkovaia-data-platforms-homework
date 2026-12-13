# Homework 7 — NYC Taxi Dashboard in Apache Superset

## Objective

Create a dashboard named `user_kprozhkovaia` and visualize NYC taxi data from the previous seminars. This work reuses the Cloudberry tables loaded in HW6 rather than copying the original CSV again.

## Environment

| Component | Configuration |
|---|---|
| SSH edge node | `team17@171.22.73.82` (`team-05-en`) |
| Database | Apache Cloudberry 2.2.0, database `idp` |
| Coordinator | `team-05-nn:5432` |
| Database account and schema | `team17` |
| BI tool | Apache Superset 6.0.0, Python 3.11 |
| Superset application | `~/hw7-superset` |
| Superset login | `user_kprozhkovaia` |
| Local Superset address | `http://localhost:18117` |
| Database connection name | `Cloudberry HW6` |
| Virtual dataset | `ksenia_rozhkovaia` |
| Dashboard | `user_kprozhkovaia` |

The Superset instance is isolated in the team account, uses SQLite for application metadata and listens only on loopback. The analytical data remain in Cloudberry. Access to the web application is through an SSH tunnel. Passwords and the metadata database are not included in the repository.

## 1. Connect to the environment

From the local terminal:

```bash
ssh team17@171.22.73.82
```

Check Cloudberry:

```bash
psql -h team-05-nn -U team17 -d idp -c \
  "SELECT current_user, current_database(), current_schema();"
```

The expected values are `team17`, `idp` and `team17`.

The database connection used by Superset is PostgreSQL-compatible:

```text
postgresql+psycopg2://team17@team-05-nn:5432/idp
```

This URI assumes the same university-network database authentication that was used for HW6.

## 2. Reproduce the dashboard automatically

Run the following on `team-05-en`, from the homework directory containing this README:

```bash
bash deploy.sh
```

This script installs the isolated Superset environment if needed, initializes the metadata database, creates the application administrator if absent, starts the service and imports the saved dashboard with its charts and dataset. Enter a password interactively when requested. An existing dashboard with the same UUID is left unchanged; an unrelated dashboard with the same title is not overwritten.

In a separate local terminal on the laptop, create an SSH tunnel:

```bash
ssh -N -L 18117:127.0.0.1:18117 team17@171.22.73.82
```

Keep that terminal open and navigate to http://localhost:18117. Log in as `user_kprozhkovaia` and open the dashboard of the same name.

To start an already installed instance without importing anything:

```bash
bash scripts/start.sh
```

For manual reconstruction or inspection, the archive `dashboard/dashboard.zip` is a native Superset asset export, preserving the existing chart configurations, dashboard layout and UUIDs. It can also be imported through the Dashboards interface. No new database tables or distribution rules are created by HW7.

## 3. Data source and distribution

The primary source is `team17.team17_kprozhkovaia_taxi`, the internal distributed table created in HW6 from the seminar file `/srv/gpfdist/taxi_small.csv`. The reference table is `public.taxi_zones`, joined on `pickup_zone_id = location_id` to obtain the borough and pickup zone names. The HW6 daily mart remains available as `team17.team17_kprozhkovaia_daily`.

The HW6 internal table uses `DISTRIBUTED BY (pickup_at)`. Pickup timestamps have high cardinality (63,586 distinct values in 100,000 rows), unlike the vendor ID or pickup day. This choice produced a nearly even distribution across both primary segments, which is preferable for parallel scans and aggregations.

The virtual dataset contains trip dates and timestamps, pickup hours, pickup zone IDs, borough and zone names, passenger counts, trip distances, trip amounts in cents and USD, and vendor IDs. The amount is converted from cents to dollars. The exact saved SQL, including the analytical filters, is recorded in `sql/dataset.sql`, extracted from the original Superset export. The dashboard therefore reports the analytical subset rather than all 100,000 raw records.

The original CSV includes 13 records with pickup dates outside January 2024. The raw HW6 table was deliberately retained unchanged; the virtual dataset applies analytical filtering without modifying the source.

## 4. Dashboard contents

The submitted dashboard displays four KPI cards and four analytical charts:

| Visualization | Chart type | Metric / grouping |
|---|---|---|
| Total Trips | Big Number | `COUNT(*)` |
| Total Revenue | Big Number | `SUM(amount_usd)` |
| Avg. Check | Big Number | `AVG(amount_usd)` |
| Mean Distance | Big Number | `AVG(trip_distance)` |
| Trips By Hour | Line Chart | Count by `pickup_hour` |
| Fare Distribution | Histogram | Distribution of `amount_usd` |
| Trips by Borough | Pie Chart | Count by `borough` |
| Top 10 Pickup Zones | Bar Chart | Count by `zone`, query row limit 10 |

The native asset archive and `results/dashboard.txt` record the actual saved configuration and complete chart inventory. The KPI chart headers are hidden in the dashboard layout; their labels remain visible below the values.

## 5. Verification results

### Original source and MPP distribution (HW7 verification of HW6 source data)

| Metric | Observed value |
|---|---:|
| CSV size | 7,063,247 bytes |
| CSV data rows (excluding header) | 100,000 |
| Internal taxi table rows | 100,000 |
| Original revenue (USD) | 3,004,380.42 |
| Segment 0 | 50,357 rows (50.357%) |
| Segment 1 | 49,643 rows (49.643%) |
| Largest/smallest segment ratio | 1.0144 |
| Taxi table size | 8,749,056 bytes |
| Daily mart size | 163,840 bytes |
| Total table size | 8,912,896 bytes |
| Trips matched to the zone reference | 100,000 |
| Unmatched source trips | 0 |

### Dashboard values observed in the final UI

| KPI | Displayed result |
|---|---:|
| Total Trips | 95,758 |
| Total Revenue | $2,945,622.36 |
| Average check | $30.76 |
| Mean trip distance | 4.27 miles |

The table above reports the exact SQL-verified KPI values. Exact current values are recorded by the SQL verification script in `results/data_checks.log`, using the actual saved virtual dataset SQL.

The hourly chart peaks around noon. Manhattan accounts for the largest share of pickups, with Queens second. JFK Airport has the highest count among the ten displayed pickup zones. The fare histogram is right-skewed; most observations lie in the lower price intervals, with relatively few expensive trips. These patterns describe the filtered seminar sample rather than all taxi trips in New York City.

The top-ten chart limits the result to ten categories and displays them in category order. The UI shows a row-limit warning; it is not evidence that the ten returned categories have failed to render. The dashboard was saved as a draft in the individual Superset instance.

## 6. Capture and validate the original dashboard

The original dashboard was created in Superset's UI. To generate the reproducible submission assets without changing it:

```bash
bash capture.sh
```

The script prompts for the existing Superset password, downloads the named dashboard via the API, preserves all asset UUIDs and the layout, and replaces the exported connection URI with the password-free university URI. It then extracts the real virtual dataset SQL and executes read-only Cloudberry checks. The output files are:

- `dashboard/dashboard.zip` — native dashboard export used by the deployment script.
- `sql/dataset.sql` — actual SQL definition.
- `results/dashboard.txt` — dashboard title, UUID, publication status and chart inventory.
- `results/data_checks.log` — source, distribution, table sizes, KPI and analytical query output.

The checks can also be run separately:

```bash
~/hw7-superset/.venv/bin/python scripts/check_data.py
```

The expected successful capture marker is `HW7_CAPTURE_OK`. The SQL checks run in a read-only transaction and do not modify HW6 tables or other users' data.

## References

- [Apache Superset documentation](https://superset.apache.org/docs/intro/)
- [Superset REST API](https://superset.apache.org/docs/rest-api/)
- [Dashboard import API](https://superset.apache.org/developer-docs/api/import-dashboard-s-with-associated-charts-datasets-databases/)
- [HW6 implementation and original validation](../hw6/README.md)
