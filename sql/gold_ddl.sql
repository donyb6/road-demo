CREATE SCHEMA IF NOT EXISTS gold;

CREATE TABLE IF NOT EXISTS gold.dim_date(
    date_key INT PRIMARY KEY,
    full_date DATE NOT NULL,
    year SMALLINT,
    quarter SMALLINT,
    month_num SMALLINT,
    month_name TEXT,
    day_of_month SMALLINT,
    day_of_week_num SMALLINT,
    day_name TEXT,
    is_weekend BOOLEAN
);

CREATE TABLE IF NOT EXISTS gold.dim_location(
    location_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    region TEXT,
    district TEXT,
    town TEXT
);

CREATE TABLE IF NOT EXISTS gold.dim_road (
    road_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    road_name TEXT,
    road_segment TEXT,
    road_type TEXT
);

CREATE TABLE IF NOT EXISTS gold.dim_conditions (
    conditions_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    weather_visibility TEXT,
    surface_condition TEXT,
    lighting TEXT
);

CREATE TABLE IF NOT EXISTS gold.dim_cause (
    cause_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cause_name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS gold.dim_contributing_factor (
    factor_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    factor_name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS gold.dim_vehicle_type (
    vehicle_type_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_type TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS gold.dim_road_defect (
    defect_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    defect_name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS gold.fact_accident (
    incident_id TEXT PRIMARY KEY,
    date_key INT REFERENCES gold.dim_date(date_key),
    location_key INT REFERENCES gold.dim_location(location_key),
    road_key INT REFERENCES gold.dim_road(road_key),
    conditions_key INT REFERENCES gold.dim_conditions(conditions_key),
    primary_cause_key INT REFERENCES gold.dim_cause(cause_key),

    incident_time TIME,
    hour_of_day SMALLINT,
    period TEXT,
    peak TEXT,

    latitude NUMERIC(9,6),
    longitude NUMERIC(9,6),
    has_coordinates BOOLEAN,

    speed_related BOOLEAN,
    speed_limit_signage_present BOOLEAN,
    posted_speed_limit_kmh SMALLINT,
    property_damaged BOOLEAN,
    resource_category TEXT,

    fatalities SMALLINT,
    serious_injuries SMALLINT,
    minor_injuries SMALLINT,
    persons_involved SMALLINT,
    estimated_damage_ghs NUMERIC(12,2), 

    dq_issue_count   SMALLINT
);

CREATE TABLE IF NOT EXISTS gold.bridge_accident_factor (
    incident_id TEXT REFERENCES gold.fact_accident(incident_id),
    factor_key INT REFERENCES gold.dim_contributing_factor(factor_key),
    PRIMARY KEY (incident_id, factor_key)
);

CREATE TABLE IF NOT EXISTS gold.bridge_accident_vehicle (
    incident_id TEXT REFERENCES gold.fact_accident(incident_id),
    vehicle_type_key INT REFERENCES gold.dim_vehicle_type(vehicle_type_key),
    PRIMARY KEY (incident_id, vehicle_type_key)
);

CREATE TABLE IF NOT EXISTS gold.bridge_accident_defect (
    incident_id TEXT REFERENCES gold.fact_accident(incident_id),
    defect_key INT REFERENCES gold.dim_road_defect(defect_key),
    PRIMARY KEY (incident_id, defect_key)
);