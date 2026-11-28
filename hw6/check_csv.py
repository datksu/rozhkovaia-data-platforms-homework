import csv
import sys
from collections import Counter
from pathlib import Path

path = Path(sys.argv[1])
columns = ['pickup_day', 'pickup_zone_id', 'passenger_count', 'trip_distance',
           'amount_cents', 'vendor_id', 'pickup_at', 'dropoff_at']
with path.open(newline='', encoding='utf-8') as f:
    reader = csv.DictReader(f)
    if reader.fieldnames != columns:
        raise SystemExit(f'Unexpected CSV header: {reader.fieldnames}')
    rows = list(reader)

counts = Counter(r['pickup_day'] for r in rows)
revenue = sum(int(r['amount_cents']) for r in rows)
unique = len({r['pickup_at'] for r in rows})
missing = sum(v.strip().lower() in ('', 'nan', 'null') for r in rows for v in r.values())
print('CSV bytes:', path.stat().st_size)
print('CSV records:', len(rows))
print('CSV revenue cents:', revenue)
print('Distinct pickup_at:', unique)
print('Missing values:', missing)
print('Daily counts:', dict(sorted(counts.items())))
print('Outside January 2024:', sum(n for d, n in counts.items() if not d.startswith('2024-01')))
expected = {'2002-12-31': 2, '2009-01-01': 1, '2023-12-31': 10,
            '2024-01-01': 70495, '2024-01-02': 29491, '2024-01-03': 1}
if (len(rows), revenue, unique, missing, dict(counts)) != (100000, 300438042, 63586, 0, expected):
    raise SystemExit('CSV differs from the inspected source; aborting')
