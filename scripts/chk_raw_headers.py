import json
from pathlib import Path

import pandas as pd


csv_path = Path(__file__).resolve().parents[1] / "data" / "raw" / "sample_200_records.csv"
data = pd.read_csv(csv_path)
output = {
    "headers": list(data.columns),
    "sample_rows": data.head().to_dict(orient="records"),
}

print(json.dumps(output, indent=2, ensure_ascii=False))