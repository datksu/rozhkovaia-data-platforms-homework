SELECT
    t.pickup_day,
    t.pickup_at,
    EXTRACT(HOUR FROM t.pickup_at)::integer AS pickup_hour,
    t.pickup_zone_id,
    z.borough,
    z.zone,
    t.passenger_count,
    t.trip_distance,
    t.amount_cents,
    t.amount_cents / 100.0 AS amount_usd,
    t.vendor_id
FROM team17.team17_kprozhkovaia_taxi AS t
LEFT JOIN public.taxi_zones AS z
    ON t.pickup_zone_id = z.location_id
WHERE t.pickup_day BETWEEN '2024-01-01' AND '2024-01-31'
    AND t.passenger_count BETWEEN 1 AND 8
    AND t.trip_distance > 0
    AND t.trip_distance <= 100
    AND t.amount_cents BETWEEN 1 AND 100000;
