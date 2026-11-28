\echo === 04a: trips by day (all source dates) ===
SELECT pickup_day, COUNT(*) AS trips, SUM(amount_cents)/100.0 AS revenue_usd,
       ROUND(AVG(trip_distance), 3) AS avg_distance,
       ROUND(AVG(amount_cents)/100.0, 2) AS avg_amount_usd
FROM team17.team17_kprozhkovaia_taxi
GROUP BY pickup_day ORDER BY pickup_day;

\echo === 04b: top 10 pickup zones in January 2024 (JOIN) ===
SELECT t.pickup_zone_id, z.borough, z.zone, COUNT(*) AS trips,
       ROUND(SUM(t.amount_cents)/100.0, 2) AS revenue_usd,
       ROUND(AVG(t.trip_distance), 3) AS avg_distance
FROM team17.team17_kprozhkovaia_taxi t
JOIN public.taxi_zones z ON t.pickup_zone_id = z.location_id
WHERE t.pickup_day >= DATE '2024-01-01' AND t.pickup_day < DATE '2024-02-01'
GROUP BY t.pickup_zone_id, z.borough, z.zone
ORDER BY trips DESC, t.pickup_zone_id LIMIT 10;

\echo === JOIN coverage: all source dates ===
SELECT COUNT(*) AS joined_rows, COUNT(z.location_id) AS matched_rows,
       COUNT(*) - COUNT(z.location_id) AS unmatched_rows
FROM team17.team17_kprozhkovaia_taxi t
LEFT JOIN public.taxi_zones z ON t.pickup_zone_id = z.location_id;

\echo === 04c: trips by pickup hour in January 2024 ===
SELECT EXTRACT(HOUR FROM pickup_at)::integer AS pickup_hour,
       COUNT(*) AS trips, ROUND(SUM(amount_cents)/100.0, 2) AS revenue_usd
FROM team17.team17_kprozhkovaia_taxi
WHERE pickup_day >= DATE '2024-01-01' AND pickup_day < DATE '2024-02-01'
GROUP BY 1 ORDER BY 1;
