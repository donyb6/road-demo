import sys
from pathlib import Path

import pandas as pd
from sqlalchemy import text


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from config.db import get_session


raw_path = ROOT / "data" / "raw" / "sample_200_records.csv"

COLUMNS = [
    "incident_id", "date", "time", "period", "peak", "day_of_week",
    "month", "year", "region", "district", "town", "road_name",
    "road_segment", "latitude", "longitude", "primary_cause",
    "contributing_factors", "vehicle_types", "weather_visibility",
    "speed_related_flag", "surface_condition", "road_type", "lighting",
    "speed_limit_signage_present", "posted_speed_limit_kmh", "road_defects",
    "fatalities", "serious_injuries", "minor_injuries", "persons_involved",
    "property_damaged", "resource_category", "estimated_damage_ghs",
    "driver_name", "licence_number", "vehicle_registration", "source",
    "ingestion_timestamp", "record_status", "data_quality_flag",
    "data_provenance",
]


def run():
    print(f"Reading raw CSV from {raw_path}...")
    df = pd.read_csv(raw_path, dtype=str, keep_default_na=False)

    missing_columns = [column for column in COLUMNS if column not in df.columns]
    unexpected_columns = [column for column in df.columns if column not in COLUMNS]
    if missing_columns or unexpected_columns:
        raise ValueError(
            f"CSV columns do not match the bronze table. "
            f"Missing: {missing_columns}; unexpected: {unexpected_columns}"
        )

    df = df[COLUMNS]
    rows = [
        {
            column: None if pd.isna(value) or value == "" else value
            for column, value in row.items()
        }
        for row in df.to_dict(orient="records")
    ]
    column_names = ", ".join(f'"{column}"' for column in COLUMNS)
    parameter_names = ", ".join(f":{column}" for column in COLUMNS)
    sql = text(
        f"INSERT INTO bronze.raw_accidents ({column_names}) "
        f"VALUES ({parameter_names})"
    )

    with get_session() as session:
        with session.begin():
            session.execute(
                sql,
                rows,
            )

    print(f"Inserted {len(df)} rows into bronze.raw_accidents.")


if __name__ == "__main__":
    run()
