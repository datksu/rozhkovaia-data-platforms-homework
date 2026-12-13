#!/usr/bin/env python3
"""Execute the virtual dataset's actual SQL using a read-only DB transaction."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
dataset = (root / "sql/dataset.sql").read_text().strip().rstrip(";")
base = (root / "scripts/validate.sql").read_text()
queries = [
    ("Dashboard KPI", """SELECT COUNT(*) AS trips, ROUND(SUM(amount_usd)::numeric,2) AS revenue_usd,
        ROUND(AVG(amount_usd)::numeric,2) AS avg_check_usd,
        ROUND(AVG(trip_distance)::numeric,2) AS avg_distance FROM dataset"""),
    ("Daily counts", """SELECT pickup_day, COUNT(*) AS trips, ROUND(SUM(amount_usd)::numeric,2) AS revenue_usd
        FROM dataset GROUP BY pickup_day ORDER BY pickup_day"""),
    ("Trips by hour", "SELECT pickup_hour, COUNT(*) AS trips FROM dataset GROUP BY pickup_hour ORDER BY pickup_hour"),
    ("Top 10 zones", "SELECT zone, COUNT(*) AS trips FROM dataset GROUP BY zone ORDER BY trips DESC, zone LIMIT 10"),
    ("Trips by borough", "SELECT borough, COUNT(*) AS trips FROM dataset GROUP BY borough ORDER BY trips DESC"),
    ("Fare distribution: range", "SELECT MIN(amount_usd) AS min_usd, MAX(amount_usd) AS max_usd FROM dataset"),
]
sql = "BEGIN READ ONLY;\n" + base + "\n"
for title, query in queries:
    sql += f"\\echo === {title} ===\nWITH dataset AS (\n{dataset}\n)\n{query};\n"
sql += "ROLLBACK;\n"
log = root / "results/data_checks.log"
with log.open("w") as out:
    source = Path("/srv/gpfdist/taxi_small.csv")
    print(f"Raw CSV bytes: {source.stat().st_size}", file=out, flush=True)
    result = subprocess.run(["psql", "-X", "-v", "ON_ERROR_STOP=1", "-P", "pager=off",
                             "-h", "team-05-nn", "-U", "team17", "-d", "idp", "-f", "-"],
                            input=sql, text=True, stdout=out, stderr=subprocess.STDOUT)
    if result.returncode == 0:
        print("HW7_DATA_CHECKS_OK", file=out)
print(log.read_text(), end="")
result.check_returncode()
