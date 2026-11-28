\echo === 01: external table via gpfdist ===
CREATE EXTERNAL TABLE team17.team17_kprozhkovaia_ext (
    pickup_day DATE,
    pickup_zone_id INTEGER,
    passenger_count NUMERIC,
    trip_distance NUMERIC,
    amount_cents BIGINT,
    vendor_id INTEGER,
    pickup_at TIMESTAMP,
    dropoff_at TIMESTAMP
)
LOCATION ('gpfdist://10.5.0.10:8081/team17/team17_kprozhkovaia_taxi.csv')
FORMAT 'CSV' (HEADER DELIMITER ',')
ENCODING 'UTF8';

SELECT COUNT(*) AS external_rows, SUM(amount_cents) AS external_revenue_cents,
       COUNT(*) = 100000 AND SUM(amount_cents) = 300438042 AS external_ok
FROM team17.team17_kprozhkovaia_ext
\gset
\echo External rows: :external_rows; revenue cents: :external_revenue_cents
\if :external_ok
\else
  \echo ERROR: external rows or revenue mismatch
  SELECT 1/0;
\endif
