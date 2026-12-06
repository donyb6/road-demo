TRUNCATE silver.accidents;

INSERT INTO silver.accidents (
    incident_id, incident_date, incident_time, period, peak, day_of_week,
    month_name, year, region, district, town, road_name, road_segment,
    latitude, longitude, primary_cause, contributing_factors, vehicle_types,
    weather_visibility, speed_related, surface_condition, road_type, lighting,
    speed_limit_signage_present, posted_speed_limit_kmh, road_defects,
    fatalities, serious_injuries, minor_injuries, persons_involved,
    property_damaged, resource_category, estimated_damage_ghs,
    source, ingestion_timestamp, record_status, data_provenance, dq_issues
)
WITH cleaned AS (
    -- trim whitespace; empty strings become NULL (real NULLs pass through)
    SELECT
        incident_id,
        NULLIF(trim(date), '') AS date,
        NULLIF(trim(time), '') AS time,
        NULLIF(trim(period), '') AS period,
        NULLIF(trim(peak), '') AS peak,
        NULLIF(trim(day_of_week), '') AS day_of_week,
        NULLIF(trim(month), '') AS month,
        NULLIF(trim(year), '') AS year,
        NULLIF(trim(region), '') AS region,
        NULLIF(trim(district), '') AS district,
        NULLIF(trim(town), '') AS town,
        NULLIF(trim(road_name), '') AS road_name,
        NULLIF(trim(road_segment), '') AS road_segment,
        NULLIF(trim(latitude), '') AS latitude,
        NULLIF(trim(longitude), '') AS longitude,
        NULLIF(trim(primary_cause), '') AS primary_cause,
        NULLIF(trim(contributing_factors), '') AS contributing_factors,
        NULLIF(trim(vehicle_types), '') AS vehicle_types,
        NULLIF(trim(weather_visibility), '') AS weather_visibility,
        NULLIF(trim(speed_related_flag), '') AS speed_related_flag,
        NULLIF(trim(surface_condition), '') AS surface_condition,
        NULLIF(trim(road_type), '') AS road_type,
        NULLIF(trim(lighting), '') AS lighting,
        NULLIF(trim(speed_limit_signage_present), '') AS signage,
        NULLIF(trim(posted_speed_limit_kmh), '') AS speed_limit,
        NULLIF(trim(road_defects), '') AS road_defects,
        NULLIF(trim(fatalities), '') AS fatalities,
        NULLIF(trim(serious_injuries), '') AS serious_injuries,
        NULLIF(trim(minor_injuries), '') AS minor_injuries,
        NULLIF(trim(persons_involved), '') AS persons_involved,
        NULLIF(trim(property_damaged), '') AS property_damaged,
        NULLIF(trim(resource_category), '') AS resource_category,
        NULLIF(trim(estimated_damage_ghs), '') AS damage,
        NULLIF(trim(source), '') AS source,
        NULLIF(trim(ingestion_timestamp), '') AS ingestion_timestamp,
        NULLIF(trim(record_status), '') AS record_status,
        NULLIF(trim(data_provenance), '') AS data_provenance
    FROM bronze.raw_accidents
),
typed AS (
    -- cast to real types (regex-guarded so bad values become NULL, not errors)
    SELECT
        incident_id,
        CASE WHEN date ~ '^\d{4}-\d{2}-\d{2}$' THEN date::date END AS incident_date,
        CASE WHEN time ~ '^\d{1,2}:\d{2}(:\d{2})?$' THEN time::time END AS incident_time,
        period, peak, day_of_week,
        month AS month_name,
        CASE WHEN year ~ '^\d+(\.0+)?$' THEN year::numeric::smallint END AS year,
        region, district, town, road_name, road_segment,
        CASE WHEN latitude  ~ '^-?\d+(\.\d+)?$' THEN latitude::numeric(9,6)  END AS latitude,
        CASE WHEN longitude ~ '^-?\d+(\.\d+)?$' THEN longitude::numeric(9,6) END AS longitude,
        primary_cause,
        string_to_array(contributing_factors, '; ') AS contributing_factors,
        string_to_array(vehicle_types, '; ') AS vehicle_types,
        weather_visibility,
        CASE upper(speed_related_flag) WHEN 'Y' THEN true WHEN 'N' THEN false END AS speed_related,
        surface_condition, road_type, lighting,
        CASE upper(signage) WHEN 'Y' THEN true WHEN 'N' THEN false END AS speed_limit_signage_present,
        CASE WHEN speed_limit ~ '^\d+(\.0+)?$' THEN speed_limit::numeric::smallint END AS posted_speed_limit_kmh,
        CASE WHEN lower(road_defects) = 'none' THEN ARRAY[]::text[] ELSE string_to_array(lower(road_defects), '; ') END AS road_defects,
        CASE WHEN fatalities       ~ '^\d+(\.0+)?$' THEN fatalities::numeric::smallint END AS fatalities,
        CASE WHEN serious_injuries ~ '^\d+(\.0+)?$' THEN serious_injuries::numeric::smallint END AS serious_injuries,
        CASE WHEN minor_injuries   ~ '^\d+(\.0+)?$' THEN minor_injuries::numeric::smallint END AS minor_injuries,
        CASE WHEN persons_involved ~ '^\d+(\.0+)?$' THEN persons_involved::numeric::smallint END AS persons_involved,
        CASE upper(property_damaged) WHEN 'Y' THEN true WHEN 'N' THEN false END AS property_damaged,
        resource_category,
        CASE WHEN damage ~ '^\d+(\.\d+)?$' THEN damage::numeric(12,2) END AS estimated_damage_ghs,
        source,
        CASE WHEN ingestion_timestamp ~ '^\d{4}-\d{2}-\d{2}T' THEN ingestion_timestamp::timestamptz END AS ingestion_timestamp,
        record_status, data_provenance
    FROM cleaned
)
-- tag problems instead of dropping rows
SELECT
    incident_id, incident_date, incident_time, period, peak, day_of_week,
    month_name, year, region, district, town, road_name, road_segment,
    latitude, longitude, primary_cause, contributing_factors, vehicle_types,
    weather_visibility, speed_related, surface_condition, road_type, lighting,
    speed_limit_signage_present, posted_speed_limit_kmh, road_defects,
    fatalities, serious_injuries, minor_injuries, persons_involved,
    property_damaged, resource_category, estimated_damage_ghs,
    source, ingestion_timestamp, record_status, data_provenance,
    array_remove(ARRAY[
        CASE WHEN incident_date IS NULL THEN 'invalid_or_missing_date' END,
        CASE WHEN incident_time IS NULL THEN 'invalid_or_missing_time' END,
        CASE WHEN incident_date IS NOT NULL
              AND day_of_week IS DISTINCT FROM trim(to_char(incident_date, 'FMDay'))
             THEN 'day_of_week_mismatch' END,
        CASE WHEN incident_date IS NOT NULL
              AND month_name IS DISTINCT FROM trim(to_char(incident_date, 'FMMonth'))
             THEN 'month_mismatch' END,
        CASE WHEN incident_date IS NOT NULL
              AND year IS DISTINCT FROM EXTRACT(year FROM incident_date)::smallint
             THEN 'year_mismatch' END,
        CASE WHEN latitude IS NULL OR longitude IS NULL THEN 'missing_coordinates' END,
        CASE WHEN latitude IS NOT NULL AND longitude IS NOT NULL
              AND NOT (latitude BETWEEN 4.5 AND 11.2 AND longitude BETWEEN -3.3 AND 1.3)
             THEN 'coordinates_outside_ghana' END,
        CASE WHEN COALESCE(fatalities,0) + COALESCE(serious_injuries,0) + COALESCE(minor_injuries,0)
                  > COALESCE(persons_involved,0)
             THEN 'casualties_exceed_persons_involved' END,
        CASE WHEN property_damaged AND estimated_damage_ghs IS NULL THEN 'damage_cost_missing' END,
        CASE WHEN property_damaged IS FALSE AND estimated_damage_ghs IS NOT NULL THEN 'damage_cost_without_damage' END,
        CASE WHEN speed_limit_signage_present AND posted_speed_limit_kmh IS NULL THEN 'signage_but_no_limit' END,
        CASE WHEN speed_limit_signage_present IS FALSE AND posted_speed_limit_kmh IS NOT NULL THEN 'limit_without_signage' END,
        CASE WHEN 'Road defect' = ANY(contributing_factors) AND COALESCE(cardinality(road_defects), 0) = 0 THEN 'road_defect_factor_without_defects' END,
        CASE WHEN primary_cause = 'Excessive speed' AND speed_related IS NOT TRUE THEN 'speed_cause_flag_mismatch' END,
        CASE WHEN incident_time IS NOT NULL AND lighting = 'Daylight'
              AND (incident_time < TIME '06:00' OR incident_time >= TIME '19:00')
             THEN 'daylight_at_night' END,
        CASE WHEN incident_time IS NOT NULL AND period = 'Night'
              AND incident_time >= TIME '06:00' AND incident_time < TIME '19:00'
             THEN 'period_time_mismatch' END
    ], NULL) AS dq_issues
FROM typed;