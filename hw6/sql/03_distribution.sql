\echo === 03: distribution by physical segment ===
SELECT gp_segment_id, COUNT(*) AS row_count,
       ROUND(100.0 * COUNT(*) / 100000, 3) AS pct
FROM team17.team17_kprozhkovaia_taxi
GROUP BY gp_segment_id
ORDER BY gp_segment_id;

WITH per_segment AS (
    SELECT gp_segment_id, COUNT(*) AS n
    FROM team17.team17_kprozhkovaia_taxi GROUP BY gp_segment_id
)
SELECT COUNT(*) AS segments, ROUND(MAX(n)::numeric / NULLIF(MIN(n),0), 4) AS skew_ratio,
       COUNT(*) = 2 AND MIN(gp_segment_id) = 0 AND MAX(gp_segment_id) = 1
         AND SUM(n) = 100000 AND MAX(n)::numeric <= 2 * MIN(n) AS distribution_ok
FROM per_segment
\gset
\echo Segments: :segments; skew ratio: :skew_ratio
\if :distribution_ok
\else
  \echo ERROR: unexpected distribution or skew above 2
  SELECT 1/0;
\endif
