\echo === 05: daily mart (CTAS) ===
CREATE TABLE team17.team17_kprozhkovaia_daily AS
SELECT pickup_day, COUNT(*) AS trip_count,
       SUM(amount_cents)/100.0 AS revenue_usd,
       AVG(trip_distance) AS avg_distance
FROM team17.team17_kprozhkovaia_taxi
GROUP BY pickup_day
DISTRIBUTED BY (pickup_day);

SELECT * FROM team17.team17_kprozhkovaia_daily ORDER BY pickup_day;
