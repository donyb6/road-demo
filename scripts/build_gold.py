import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

from sqlalchemy import text

from config.db import get_session

SQL_DIR = PROJECT_ROOT / "sql"


def run_file(session, filename):
    sql = (SQL_DIR / filename).read_text(encoding="utf-8")
    session.connection().exec_driver_sql(sql)
    print(f"  ran {filename}")


def scalar(session, sql):
    return session.execute(text(sql)).scalar()


def verify(session):
    """Return a list of (check, actual, expected, ok)."""
    silver = scalar(session, "SELECT count(*) FROM silver.accidents")

    checks = [
        ("fact rows = silver rows",
         scalar(session, "SELECT count(*) FROM gold.fact_accident"), silver),
        ("facts with a missing dimension key",
         scalar(session, """
            SELECT count(*) FROM gold.fact_accident
            WHERE date_key IS NULL OR location_key IS NULL OR road_key IS NULL
               OR conditions_key IS NULL OR primary_cause_key IS NULL"""), 0),
        ("orphan rows in bridge_accident_factor",
         scalar(session, """
            SELECT count(*) FROM gold.bridge_accident_factor b
            LEFT JOIN gold.fact_accident f USING (incident_id)
            WHERE f.incident_id IS NULL"""), 0),
        ("orphan rows in bridge_accident_vehicle",
         scalar(session, """
            SELECT count(*) FROM gold.bridge_accident_vehicle b
            LEFT JOIN gold.fact_accident f USING (incident_id)
            WHERE f.incident_id IS NULL"""), 0),
        ("orphan rows in bridge_accident_defect",
         scalar(session, """
            SELECT count(*) FROM gold.bridge_accident_defect b
            LEFT JOIN gold.fact_accident f USING (incident_id)
            WHERE f.incident_id IS NULL"""), 0),
        ("fatalities: gold = silver",
         scalar(session, "SELECT coalesce(sum(fatalities),0) FROM gold.fact_accident"),
         scalar(session, "SELECT coalesce(sum(fatalities),0) FROM silver.accidents")),
        ("damage cost: gold = silver",
         scalar(session, "SELECT coalesce(sum(estimated_damage_ghs),0) FROM gold.fact_accident"),
         scalar(session, "SELECT coalesce(sum(estimated_damage_ghs),0) FROM silver.accidents")),
    ]
    return [(name, actual, expected, actual == expected) for name, actual, expected in checks]


def print_table_counts(session):
    tables = [
        "dim_date", "dim_location", "dim_road", "dim_conditions", "dim_cause",
        "dim_contributing_factor", "dim_vehicle_type", "dim_road_defect",
        "fact_accident",
        "bridge_accident_factor", "bridge_accident_vehicle", "bridge_accident_defect",
    ]
    print("\nRow counts:")
    for t in tables:
        print(f"  gold.{t:<28} {scalar(session, f'SELECT count(*) FROM gold.{t}')}")


def main():
    session = get_session()
    try:
        print("Building gold layer...")
        run_file(session, "gold_ddl.sql")
        run_file(session, "gold_load.sql")

        results = verify(session)
        failed = [r for r in results if not r[3]]

        if failed:
            session.rollback()
            print("\nVerification FAILED, rolled back (gold unchanged):")
            for name, actual, expected, _ in failed:
                print(f"  {name}: got {actual}, expected {expected}")
            sys.exit(1)

        session.commit()
        print("\nVerification passed:")
        for name, actual, expected, _ in results:
            print(f"  OK  {name}: {actual}")
        print_table_counts(session)
        print("\nGold build complete.")
    except Exception:
        session.rollback()
        print("\nBuild failed, rolled back.")
        raise
    finally:
        session.close()


if __name__ == "__main__":
    main()