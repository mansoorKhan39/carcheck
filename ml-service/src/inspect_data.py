"""Look at a raw CSV BEFORE using it.   Run:  python -m src.inspect_data data/raw/yourfile.csv
Prints: rows, which of your columns we recognised, what cleaning would drop, newest model year (data age)."""
import sys
from pathlib import Path

import pandas as pd

from . import config as C
from .clean_data import clean, map_columns, parse_number


def main():
    if len(sys.argv) < 2:
        sys.exit("Usage: python -m src.inspect_data data/raw/yourfile.csv")
    path = Path(sys.argv[1])
    raw = pd.read_csv(path, low_memory=False)
    print(f"File: {path.name}\nRows: {len(raw)}\nColumns: {list(raw.columns)}")
    try:
        mapping = map_columns(raw)
    except ValueError as e:
        print(f"\nPROBLEM: {e}")
        return
    print("\nColumns we recognised (ours <- yours):")
    for k, v in mapping.items():
        print(f"  {k:13s} <- {v}")
    absent = [c for c in ["city", "fuel", "transmission", "engine_cc"] if c not in mapping]
    if absent:
        print(f"  not in this file (will be 'unknown'): {absent}")
    year = C.SOURCE_YEARS.get(path.name)
    if year is None:  # not registered yet: guess from the newest model year so the report is fair
        years = raw[mapping["year"]].map(parse_number)
        year = int(min(years[years.between(C.YEAR_MIN, C.YEAR_MAX)].max(), C.REF_YEAR))
        print(f"\n(File not in SOURCE_YEARS: assuming it was collected in {year}, the newest model year, for this report.)")
    cleaned, rep = clean(raw, source_year=year)
    print(f"\nAfter cleaning: {rep['rows_out']} of {rep['rows_in']} rows kept")
    for reason, n in rep["dropped"].items():
        print(f"  dropped {n:>6}  {reason}")
    newest, oldest = int(cleaned["year"].max()), int(cleaned["year"].min())
    print(f"\nModel years: {oldest} to {newest}")
    print(f"Price (PKR): median {int(cleaned['price'].median()):,}, min {int(cleaned['price'].min()):,}, max {int(cleaned['price'].max()):,}")
    print("Most common make+model:")
    print(cleaned.groupby(["make", "model"]).size().sort_values(ascending=False).head(5).to_string())
    print(f"\nData age: the newest car is model year {newest}. The file was probably collected around then.")
    if path.name not in C.SOURCE_YEARS:
        print(f"-> Add  \"{path.name}\": {newest}  to SOURCE_YEARS in src/config.py if that is right.")
    if newest < C.REF_YEAR - 1:
        print(f"WARNING: this data looks old (today is {C.REF_YEAR}). Prices in it are older prices.")


if __name__ == "__main__":
    main()
