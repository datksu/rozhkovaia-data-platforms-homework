\echo === Connection ===
SELECT current_user, current_database(), current_schema();
SELECT content, role, status, hostname
FROM gp_segment_configuration ORDER BY content, role;

\echo === HW6 source table ===
SELECT COUNT(*) AS raw_rows, COUNT(DISTINCT pickup_at) AS unique_pickup_at,
       ROUND(SUM(amount_cents)/100.0,2) AS raw_revenue_usd
FROM team17.team17_kprozhkovaia_taxi;

\echo === Physical distribution ===
SELECT gp_segment_id, COUNT(*) AS rows,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),3) AS pct
FROM team17.team17_kprozhkovaia_taxi GROUP BY gp_segment_id ORDER BY gp_segment_id;

SELECT ROUND(MAX(n)::numeric / NULLIF(MIN(n),0),4) AS skew_ratio
FROM (SELECT COUNT(*) AS n FROM team17.team17_kprozhkovaia_taxi GROUP BY gp_segment_id) s;

\echo === Database sizes ===
SELECT 'taxi' AS table_name,
       pg_total_relation_size('team17.team17_kprozhkovaia_taxi') AS bytes
UNION ALL
SELECT 'daily', pg_total_relation_size('team17.team17_kprozhkovaia_daily');

\echo === Reference coverage ===
SELECT COUNT(*) AS joined_rows, COUNT(z.location_id) AS matched_rows
FROM team17.team17_kprozhkovaia_taxi t
LEFT JOIN public.taxi_zones z ON t.pickup_zone_id = z.location_id;
