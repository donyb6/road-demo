CREATE OR REPLACE VIEW gold.v_accident_full AS
SELECT
    f.incident_id,
    d.full_date, d.year, d.quarter, d.month_name, d.day_name, d.is_weekend,
    f.incident_time, f.hour_of_day, f.period, f.peak,
    l.region, l.district, l.town,
    r.road_name, r.road_segment, r.road_type,
    c.weather_visibility, c.surface_condition, c.lighting,
    pc.cause_name AS primary_cause,
    f.speed_related, f.speed_limit_signage_present, f.posted_speed_limit_kmh,
    f.latitude, f.longitude, f.has_coordinates,
    f.fatalities, f.serious_injuries, f.minor_injuries, f.persons_involved,
    f.property_damaged, f.resource_category, f.estimated_damage_ghs,
    f.dq_issue_count,
    (SELECT string_agg(cf.factor_name, '; ' ORDER BY cf.factor_name)
       FROM gold.bridge_accident_factor AS b
       JOIN gold.dim_contributing_factor AS cf USING (factor_key)
      WHERE b.incident_id = f.incident_id)  AS contributing_factors,
    (SELECT string_agg(v.vehicle_type, '; ' ORDER BY v.vehicle_type)
       FROM gold.bridge_accident_vehicle AS b
       JOIN gold.dim_vehicle_type AS v USING (vehicle_type_key)
      WHERE b.incident_id = f.incident_id)  AS vehicle_types,
    (SELECT string_agg(rd.defect_name, '; ' ORDER BY rd.defect_name)
       FROM gold.bridge_accident_defect AS b
       JOIN gold.dim_road_defect AS rd USING (defect_key)
      WHERE b.incident_id = f.incident_id)  AS road_defects
FROM gold.fact_accident AS f
LEFT JOIN gold.dim_date AS d  USING (date_key)
LEFT JOIN gold.dim_location AS l  USING (location_key)
LEFT JOIN gold.dim_road AS r  USING (road_key)
LEFT JOIN gold.dim_conditions AS c  USING (conditions_key)
LEFT JOIN gold.dim_cause AS pc ON pc.cause_key = f.primary_cause_key;

SELECT * FROM gold.v_accident_full LIMIT 10;

-- overall totals
SELECT
    COUNT(*) AS accidents,
    SUM(fatalities) AS deaths,
    SUM(serious_injuries) AS serious_injuries,
    SUM(minor_injuries) AS minor_injuries,
    SUM(persons_involved) AS persons_involved,
    COUNT(*) FILTER (WHERE property_damaged) AS accidents_with_damage,
    COUNT(estimated_damage_ghs) AS damage_cost_recorded,
    SUM(estimated_damage_ghs) AS total_damage_ghs,
    ROUND(AVG(estimated_damage_ghs), 2) AS avg_damage_ghs,
    ROUND(100.0 * SUM(fatalities) / SUM(persons_involved), 1) AS deaths_pct_of_persons
FROM gold.v_accident_full;

-- accidents and casualties by region
SELECT region, COUNT(*) AS accidents, SUM(fatalities) AS deaths,
       SUM(serious_injuries) AS serious, SUM(minor_injuries) AS minor
FROM gold.v_accident_full
GROUP BY region
ORDER BY accidents DESC;

-- top 10 most dangerous road segments
SELECT road_name, road_segment, COUNT(*) AS accidents, SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY road_name, road_segment
ORDER BY deaths DESC, accidents DESC
LIMIT 10;

-- accidents and fatalities by hour of day
SELECT hour_of_day, COUNT(*) AS accidents, SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- day vs night, peak vs off-peak
SELECT period, peak, COUNT(*) AS accidents, SUM(fatalities) AS deaths,
       ROUND(100.0 * SUM(fatalities) / COUNT(*), 1) AS deaths_per_100_accidents
FROM gold.v_accident_full
GROUP BY period, peak
ORDER BY period, peak;

-- weekend vs weekday
SELECT day_name, is_weekend, COUNT(*) AS accidents, SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY day_name, is_weekend
ORDER BY accidents DESC;

-- accidents per month and year
SELECT year, quarter, COUNT(*) AS accidents, COUNT(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY year, quarter
ORDER BY year, quarter;

-- primary cause ranked by deadliness
SELECT primary_cause, COUNT(*) AS accidents, SUM(fatalities) AS deaths,
       ROUND(100.0 * SUM(fatalities) / COUNT(*), 1) AS deaths_per_100_accidents
FROM gold.v_accident_full
GROUP BY primary_cause
ORDER BY deaths DESC;

-- weather, surface and lighting
SELECT lighting, surface_condition, COUNT(*) AS accidents, SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY lighting, surface_condition
ORDER BY accidents DESC;

-- damage cost by road type
SELECT road_type, COUNT(*) AS accidents,
       COUNT(estimated_damage_ghs) AS with_cost,
       SUM(estimated_damage_ghs) AS total_cost,
       ROUND(AVG(estimated_damage_ghs),2) AS avg_cost
FROM gold.v_accident_full
GROUP BY road_type
ORDER BY total_cost DESC NULLS LAST;

-- speed related accidents
SELECT speed_related, speed_limit_signage_present,
       COUNT(*) AS accidents, SUM(fatalities) AS deaths
FROM gold.v_accident_full
GROUP BY speed_related, speed_limit_signage_present
ORDER BY accidents DESC;

-- accidents by vehicle types
SELECT v.vehicle_type, COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_vehicle AS b
JOIN gold.dim_vehicle_type AS v USING (vehicle_type_key)
GROUP BY v.vehicle_type
ORDER BY accidents DESC;

-- accidents by contributing factors
SELECT cf.factor_name, COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_factor AS b
JOIN gold.dim_contributing_factor AS cf USING (factor_key)
GROUP BY cf.factor_name
ORDER BY accidents DESC;

-- accidents by road defects
SELECT rd.defect_name, COUNT(DISTINCT b.incident_id) AS accidents
FROM gold.bridge_accident_defect AS b
JOIN gold.dim_road_defect AS rd USING (defect_key)
GROUP BY rd.defect_name
ORDER BY accidents DESC;

-- Deaths by vehicle type (no double counting)
SELECT v.vehicle_type,
       COUNT(*) AS accidents_involving,
       SUM(f.fatalities) AS deaths_in_accidents
FROM gold.fact_accident AS f
JOIN gold.bridge_accident_vehicle AS b USING (incident_id)
JOIN gold.dim_vehicle_type AS v USING (vehicle_type_key)
GROUP BY v.vehicle_type
ORDER BY deaths_in_accidents DESC;

-- map data
SELECT incident_id, latitude, longitude, primary_cause, fatalities
FROM gold.v_accident_full
WHERE has_coordinates;