TRUNCATE
    gold.bridge_accident_factor, gold.bridge_accident_vehicle, gold.bridge_accident_defect,
    gold.fact_accident,
    gold.dim_date, gold.dim_location, gold.dim_road, gold.dim_conditions,
    gold.dim_cause, gold.dim_contributing_factor, gold.dim_vehicle_type, gold.dim_road_defect
RESTART IDENTITY;


INSERT INTO gold.dim_date
SELECT
    to_char(g.full_date, 'YYYYMMDD')::int,
    g.full_date,
    EXTRACT(year FROM g.full_date)::smallint,
    EXTRACT(quarter FROM g.full_date)::smallint,
    EXTRACT(month FROM g.full_date)::smallint,
    trim(to_char(g.full_date, 'FMMonth')),
    EXTRACT(day FROM g.full_date)::smallint,
    EXTRACT(isodow FROM g.full_date)::smallint,
    trim(to_char(g.full_date, 'FMDay')),
    EXTRACT(isodow  FROM g.full_date) IN (6, 7)
FROM (
    SELECT d::date AS full_date
    FROM generate_series(
        (SELECT min(incident_date) FROM silver.accidents),
        (SELECT max(incident_date) FROM silver.accidents),
        interval '1 day'
    ) AS s(d)
) AS g;

INSERT INTO gold.dim_location (region, district, town)
SELECT DISTINCT region, district, town
FROM silver.accidents
ORDER BY region, district, town;

INSERT INTO gold.dim_road (road_name, road_segment, road_type)
SELECT DISTINCT road_name, road_segment, road_type
FROM silver.accidents
ORDER BY road_name, road_segment;

INSERT INTO gold.dim_conditions (weather_visibility, surface_condition, lighting)
SELECT DISTINCT weather_visibility, surface_condition, lighting
FROM silver.accidents;

INSERT INTO gold.dim_cause (cause_name)
SELECT DISTINCT primary_cause
FROM silver.accidents
WHERE primary_cause IS NOT NULL
ORDER BY 1;

INSERT INTO gold.dim_contributing_factor (factor_name)
SELECT DISTINCT u.x
FROM silver.accidents AS a, unnest(a.contributing_factors) AS u(x)
ORDER BY 1;

INSERT INTO gold.dim_vehicle_type (vehicle_type)
SELECT DISTINCT u.x
FROM silver.accidents AS a, unnest(a.vehicle_types) AS u(x)
ORDER BY 1;

INSERT INTO gold.dim_road_defect (defect_name)
SELECT DISTINCT u.x
FROM silver.accidents AS a, unnest(a.road_defects) AS u(x)
ORDER BY 1;

INSERT INTO gold.fact_accident
SELECT
    a.incident_id,
    d.date_key,
    l.location_key,
    r.road_key,
    c.conditions_key,
    pc.cause_key,
    a.incident_time,
    EXTRACT(hour FROM a.incident_time)::smallint,
    a.period,
    a.peak,
    a.latitude,
    a.longitude,
    (a.latitude IS NOT NULL AND a.longitude IS NOT NULL),
    a.speed_related,
    a.speed_limit_signage_present,
    a.posted_speed_limit_kmh,
    a.property_damaged,
    a.resource_category,
    a.fatalities,
    a.serious_injuries,
    a.minor_injuries,
    a.persons_involved,
    a.estimated_damage_ghs,
    cardinality(a.dq_issues)::smallint
FROM silver.accidents AS a
LEFT JOIN gold.dim_date AS d 
    ON d.full_date = a.incident_date
LEFT JOIN gold.dim_location AS l   
    ON l.region   IS NOT DISTINCT FROM a.region
        AND l.district IS NOT DISTINCT FROM a.district
        AND l.town IS NOT DISTINCT FROM a.town
LEFT JOIN gold.dim_road AS r
     ON r.road_name IS NOT DISTINCT FROM a.road_name
        AND r.road_segment IS NOT DISTINCT FROM a.road_segment
        AND r.road_type IS NOT DISTINCT FROM a.road_type
LEFT JOIN gold.dim_conditions AS c 
    ON c.weather_visibility IS NOT DISTINCT FROM a.weather_visibility
        AND c.surface_condition IS NOT DISTINCT FROM a.surface_condition
        AND c.lighting IS NOT DISTINCT FROM a.lighting
LEFT JOIN gold.dim_cause AS pc
     ON pc.cause_name = a.primary_cause;


INSERT INTO gold.bridge_accident_factor (incident_id, factor_key)
SELECT DISTINCT a.incident_id, f.factor_key
FROM silver.accidents AS a
CROSS JOIN LATERAL unnest(a.contributing_factors) AS u(x)
JOIN gold.dim_contributing_factor AS f ON f.factor_name = u.x;

INSERT INTO gold.bridge_accident_vehicle (incident_id, vehicle_type_key)
SELECT DISTINCT a.incident_id, v.vehicle_type_key
FROM silver.accidents AS a
CROSS JOIN LATERAL unnest(a.vehicle_types) AS u(x)
JOIN gold.dim_vehicle_type AS v ON v.vehicle_type = u.x;

INSERT INTO gold.bridge_accident_defect (incident_id, defect_key)
SELECT DISTINCT a.incident_id, d.defect_key
FROM silver.accidents AS a
CROSS JOIN LATERAL unnest(a.road_defects) AS u(x)
JOIN gold.dim_road_defect AS d ON d.defect_name = u.x;