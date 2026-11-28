\echo === 06: validate mart, statistics, sizes and cleanup ===
SELECT COUNT(*) AS days, SUM(trip_count) AS mart_trips, SUM(revenue_usd) AS mart_revenue_usd,
       COUNT(*) = 6 AND SUM(trip_count) = 100000 AND SUM(revenue_usd) = 3004380.42 AS mart_ok
FROM team17.team17_kprozhkovaia_daily
\gset
\echo Mart days: :days; trips: :mart_trips; revenue USD: :mart_revenue_usd
\if :mart_ok
\else
  \echo ERROR: mart totals mismatch
  SELECT 1/0;
\endif

ANALYZE team17.team17_kprozhkovaia_taxi;
ANALYZE team17.team17_kprozhkovaia_daily;

-- Disk usage across primary segments, including TOAST/auxiliary objects.
SELECT sotdtablename AS table_name,
       COALESCE(sotdsize,0)+COALESCE(sotdtoastsize,0)+COALESCE(sotdadditionalsize,0) AS bytes,
       pg_size_pretty((COALESCE(sotdsize,0)+COALESCE(sotdtoastsize,0)+COALESCE(sotdadditionalsize,0))::bigint) AS size
FROM gp_toolkit.gp_size_of_table_disk
WHERE sotdschemaname='team17' AND sotdtablename IN ('team17_kprozhkovaia_taxi','team17_kprozhkovaia_daily')
ORDER BY sotdtablename;

SELECT COUNT(*) AS sized_tables, SUM(COALESCE(sotdsize,0)+COALESCE(sotdtoastsize,0)+COALESCE(sotdadditionalsize,0)) AS total_bytes,
       COUNT(*) = 2 AND SUM(COALESCE(sotdsize,0)+COALESCE(sotdtoastsize,0)+COALESCE(sotdadditionalsize,0)) <= 1073741824 AS size_ok
FROM gp_toolkit.gp_size_of_table_disk
WHERE sotdschemaname='team17' AND sotdtablename IN ('team17_kprozhkovaia_taxi','team17_kprozhkovaia_daily')
\gset
\echo Total database bytes: :total_bytes
\if :size_ok
\else
  \echo ERROR: size check failed
  SELECT 1/0;
\endif

DROP EXTERNAL TABLE team17.team17_kprozhkovaia_ext;
