REGION_FILTER = "(CARDINALITY(CAST(:regions AS TEXT[])) = 0 OR region = ANY(CAST(:regions AS TEXT[])))"
A_REGION_FILTER = "(CARDINALITY(CAST(:regions AS TEXT[])) = 0 OR a.region = ANY(CAST(:regions AS TEXT[])))"

REGIONS = """
SELECT DISTINCT region
FROM gold.v_accident_full
ORDER BY region
"""

KPIS = f"""
SELECT
    COUNT(*) AS accidents,
    COALESCE(SUM(fatalities), 0) AS deaths,
    COALESCE(SUM(serious_injuries), 0) AS serious_injuries,
    COALESCE(SUM(minor_injuries), 0) AS minor_injuries,
    COUNT(estimated_damage_ghs) AS damage_cost_recorded,
    COALESCE(SUM(estimated_damage_ghs), 0) AS total_damage_ghs
FROM gold.v_accident_full
WHERE {REGION_FILTER}
"""

BY_REGION = """
SELECT
    region,
    COUNT(*) AS accidents,
    SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY region
ORDER BY accidents DESC
"""

BY_HOUR = f"""
SELECT
    hour_of_day,
    COUNT(*) AS accidents
FROM gold.v_accident_full
WHERE {REGION_FILTER}
GROUP BY hour_of_day
ORDER BY hour_of_day
"""

BY_CAUSE = f"""
SELECT
    primary_cause,
    COUNT(*) AS accidents,
    SUM(fatalities) AS deaths
FROM gold.v_accident_full
WHERE {REGION_FILTER}
GROUP BY primary_cause
ORDER BY accidents DESC
"""

BY_DAY = f"""
SELECT
    day_name,
    COUNT(*) AS accidents
FROM gold.v_accident_full
WHERE {REGION_FILTER}
GROUP BY day_name, EXTRACT(ISODOW FROM full_date)
ORDER BY EXTRACT(ISODOW FROM full_date)
"""

PERIOD_PEAK = f"""
SELECT
    period,
    peak,
    COUNT(*) AS accidents,
    SUM(fatalities) AS deaths
FROM gold.v_accident_full
WHERE {REGION_FILTER}
GROUP BY period, peak
ORDER BY period, peak
"""

TOP_ROAD_SEGMENTS = f"""
SELECT
    road_name,
    road_segment,
    COUNT(*) AS accidents,
    SUM(fatalities) AS deaths
FROM gold.v_accident_full
WHERE {REGION_FILTER}
GROUP BY road_name, road_segment
ORDER BY deaths DESC, accidents DESC
LIMIT 10
"""

BY_VEHICLE = f"""
SELECT
    v.vehicle_type,
    COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_vehicle AS b
JOIN gold.dim_vehicle_type AS v USING (vehicle_type_key)
JOIN gold.v_accident_full AS a USING (incident_id)
WHERE {A_REGION_FILTER}
GROUP BY v.vehicle_type
ORDER BY accidents DESC
"""

BY_FACTOR = f"""
SELECT
    cf.factor_name,
    COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_factor AS b
JOIN gold.dim_contributing_factor AS cf USING (factor_key)
JOIN gold.v_accident_full AS a USING (incident_id)
WHERE {A_REGION_FILTER}
GROUP BY cf.factor_name
ORDER BY accidents DESC
"""

BY_DEFECT = f"""
SELECT
    rd.defect_name,
    COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_defect AS b
JOIN gold.dim_road_defect AS rd USING (defect_key)
JOIN gold.v_accident_full AS a USING (incident_id)
WHERE {A_REGION_FILTER}
GROUP BY rd.defect_name
ORDER BY accidents DESC
"""

MAP_POINTS = f"""
SELECT
    latitude AS lat,
    longitude AS lon
FROM gold.v_accident_full
WHERE has_coordinates AND {REGION_FILTER}
"""