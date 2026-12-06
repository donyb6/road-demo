import warnings
import pytest

from sqlalchemy import text
from config.db import get_session

TABLE = "silver.accidents"


@pytest.fixture(scope="session")
def session():
    s = get_session()
    yield s
    s.close()
    
CHECKS = [
    # id
    ("id_not_null_or_blank", "error", "incident_id IS NULL OR trim(incident_id) = ''"),

    # date
    ("date_not_null", "error", "incident_date IS NULL"),
    ("date_in_valid_range", "error",
     "incident_date < DATE '2015-01-01' OR incident_date > current_date"),
    ("day_month_year_match_date", "error",
     """incident_date IS NOT NULL AND (
            day_of_week IS DISTINCT FROM trim(to_char(incident_date, 'FMDay'))
         OR month_name  IS DISTINCT FROM trim(to_char(incident_date, 'FMMonth'))
         OR year        IS DISTINCT FROM EXTRACT(year FROM incident_date)::smallint)"""),

    # location
    ("region_district_town_present", "error",
     "region IS NULL OR district IS NULL OR town IS NULL"),
    ("coordinates_present", "warn", "latitude IS NULL OR longitude IS NULL"),
    ("coordinates_inside_ghana", "error",
     """latitude IS NOT NULL AND longitude IS NOT NULL
        AND NOT (latitude BETWEEN 4.5 AND 11.2 AND longitude BETWEEN -3.3 AND 1.3)"""),

    # time
    ("time_not_null", "error", "incident_time IS NULL"),
    ("period_matches_time", "error",
     """incident_time IS NOT NULL AND period = 'Night'
        AND incident_time >= TIME '06:00' AND incident_time < TIME '19:00'"""),
    ("daylight_not_at_night", "error",
     """incident_time IS NOT NULL AND lighting = 'Daylight'
        AND (incident_time < TIME '06:00' OR incident_time >= TIME '19:00')"""),

    # road
    ("road_segment_present", "error", "road_segment IS NULL"),
    ("road_name_present", "error", "road_name IS NULL"),

    # persons vs casualties
    ("casualty_counts_not_null", "error",
     """fatalities IS NULL OR serious_injuries IS NULL
        OR minor_injuries IS NULL OR persons_involved IS NULL"""),
    ("no_negative_counts", "error",
     """fatalities < 0 OR serious_injuries < 0
        OR minor_injuries < 0 OR persons_involved < 0"""),
    ("casualties_not_more_than_persons", "error",
     """COALESCE(fatalities,0) + COALESCE(serious_injuries,0) + COALESCE(minor_injuries,0)
        > COALESCE(persons_involved,0)"""),
    ("persons_involved_at_least_1", "error", "persons_involved < 1"),

    # other
    ("period_valid_values", "error", "period IS NULL OR period NOT IN ('Day','Night')"),
    ("peak_valid_values", "error", "peak IS NULL OR peak NOT IN ('Peak','Off-peak')"),
    ("primary_cause_present", "error", "primary_cause IS NULL"),
    ("vehicle_types_present", "error",
     "vehicle_types IS NULL OR cardinality(vehicle_types) = 0"),
    ("damage_cost_matches_property_damaged", "warn",
     """(property_damaged AND estimated_damage_ghs IS NULL)
        OR (property_damaged IS FALSE AND estimated_damage_ghs IS NOT NULL)"""),
    ("damage_cost_not_negative", "error", "estimated_damage_ghs < 0"),
    ("speed_limit_matches_signage", "warn",
     """(speed_limit_signage_present AND posted_speed_limit_kmh IS NULL)
        OR (speed_limit_signage_present IS FALSE AND posted_speed_limit_kmh IS NOT NULL)"""),
    ("speed_limit_reasonable", "error", "posted_speed_limit_kmh NOT BETWEEN 10 AND 140"),
    ("speed_cause_matches_flag", "warn",
     "primary_cause = 'Excessive speed' AND speed_related IS NOT TRUE"),
    ("road_defect_factor_has_defects", "warn",
     """'road defect' = ANY(contributing_factors)
        AND COALESCE(cardinality(road_defects), 0) = 0"""),
]

    
def count(session, where):
    return session.execute(
        text(f"SELECT count(*) FROM {TABLE} WHERE {where}")
    ).scalar()


@pytest.mark.parametrize("name,severity,where", CHECKS, ids=[c[0] for c in CHECKS])
def test_row_level_check(session, name, severity, where):
    bad = count(session, where)
    if severity == "warn":
        if bad:
            warnings.warn(f"{name}: {bad} row(s) failed", UserWarning)
        return
    
def test_id_unique(session):
    dupes = session.execute(
        text(f"SELECT count(*) - count(DISTINCT incident_id) FROM {TABLE}")
    ).scalar()
    assert dupes == 0, "duplicate incident_id values found"


def test_row_count_matches_bronze(session):
    silver = session.execute(text(f"SELECT count(*) FROM {TABLE}")).scalar()
    bronze = session.execute(text("SELECT count(*) FROM bronze.raw_accidents")).scalar()
    assert silver == bronze, f"silver has {silver} rows, bronze has {bronze}"