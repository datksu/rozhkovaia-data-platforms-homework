\echo === 02: distributed internal table ===
CREATE TABLE team17.team17_kprozhkovaia_taxi (
    pickup_day DATE,
    pickup_zone_id INTEGER,
    passenger_count NUMERIC,
    trip_distance NUMERIC,
    amount_cents BIGINT,
    vendor_id INTEGER,
    pickup_at TIMESTAMP,
    dropoff_at TIMESTAMP
) DISTRIBUTED BY (pickup_at);

INSERT INTO team17.team17_kprozhkovaia_taxi
SELECT * FROM team17.team17_kprozhkovaia_ext;

SELECT COUNT(*) AS internal_rows, SUM(amount_cents) AS internal_revenue_cents,
       COUNT(DISTINCT pickup_at) AS unique_pickup_at,
       COUNT(*) = 100000 AND SUM(amount_cents) = 300438042
         AND COUNT(DISTINCT pickup_at) = 63586 AND COUNT(pickup_at) = COUNT(*) AS internal_ok
FROM team17.team17_kprozhkovaia_taxi
\gset
\echo Internal rows: :internal_rows; revenue cents: :internal_revenue_cents; unique pickup_at: :unique_pickup_at
\if :internal_ok
\else
  \echo ERROR: internal table differs from source
  SELECT 1/0;
\endif
ANALYZE team17.team17_kprozhkovaia_taxi;
\d+ team17.team17_kprozhkovaia_taxi
