"""Step 1: raw Kaggle/own CSVs  ->  one clean CSV.
Run:  python -m src.clean_data
Put raw CSV files in data/raw/ first. Check a file first with:  python -m src.inspect_data data/raw/<file>.csv"""
import re
import sys

import numpy as np
import pandas as pd

from . import config as C
from .features import norm_fuel, norm_text, norm_transmission

_NUM = re.compile(r"(\d+(?:\.\d+)?)")


def _first_number(v):
    if pd.isna(v):
        return np.nan
    if isinstance(v, (int, float, np.integer, np.floating)):
        return float(v)
    m = _NUM.search(str(v).lower().replace(",", ""))
    return float(m.group(1)) if m else np.nan


def parse_price(v):
    """'PKR 32.5 lakh' -> 3250000, '3,250,000' -> 3250000, '1.2 crore' -> 12000000."""
    x = _first_number(v)
    if pd.isna(x) or isinstance(v, (int, float, np.integer, np.floating)):
        return x
    s = str(v).lower()
    if "crore" in s:
        return x * 1e7
    if any(u in s for u in ("lakh", "lac")):
        return x * 1e5
    if "million" in s:
        return x * 1e6
    return x


def parse_number(v):
    """'45,000 km' -> 45000, '1300 cc' -> 1300."""
    return _first_number(v)


def _norm_header(c):
    return re.sub(r"[^a-z0-9]+", "_", str(c).lower()).strip("_")


def map_columns(df):
    headers = {_norm_header(c): c for c in df.columns}
    mapping = {}
    for canon, names in C.ALIASES.items():
        for n in names:
            if n in headers:
                mapping[canon] = headers[n]
                break
    missing = [c for c in C.REQUIRED if c not in mapping]
    if missing:
        raise ValueError(
            f"Required columns not found: {missing}. Found headers: {list(df.columns)}. "
            "Add your header names to ALIASES in src/config.py."
        )
    return mapping


def clean(raw, source_year=None):
    """Returns (clean_df, report). report counts every dropped row and why.
    source_year = year the data was collected (see SOURCE_YEARS in config.py)."""
    source_year = source_year or C.DEFAULT_SOURCE_YEAR
    mapping = map_columns(raw)
    d = pd.DataFrame({canon: raw[col] for canon, col in mapping.items()})
    for optional in ["city", "fuel", "transmission", "engine_cc"]:
        if optional not in d:
            d[optional] = np.nan
    report = {"rows_in": int(len(d)), "dropped": {}}

    d["price"] = d["price"].map(parse_price).round(-3)  # removes float noise like 1760000.0000000002
    d["mileage"] = d["mileage"].map(parse_number)
    d["year"] = d["year"].map(parse_number)
    d["engine_cc"] = d["engine_cc"].map(parse_number)
    for col in ["make", "model", "city"]:
        d[col] = d[col].map(norm_text)
    d["fuel"] = d["fuel"].map(norm_fuel)
    d["transmission"] = d["transmission"].map(norm_transmission)

    def drop(mask, reason):
        nonlocal d
        n = int(mask.sum())
        if n:
            report["dropped"][reason] = n
        d = d[~mask].copy()

    drop(d[["price", "mileage", "year"]].isna().any(axis=1), "missing price/mileage/year")
    drop((d["make"] == "unknown") | (d["model"] == "unknown"), "missing make/model")
    drop(~d["price"].between(C.PRICE_MIN, C.PRICE_MAX), "price out of range")
    drop(~d["mileage"].between(0, C.MILEAGE_MAX), "mileage out of range")
    drop(~d["year"].between(C.YEAR_MIN, C.YEAR_MAX), "year out of range")
    age_then = source_year - d["year"]  # age when the data was collected
    drop((d["mileage"] < C.MIN_PLAUSIBLE_KM) & (age_then >= C.MIN_AGE_FOR_KM_CHECK),
         "mileage implausibly low for the car's age")
    bad_cc = d["engine_cc"].notna() & ~d["engine_cc"].between(C.ENGINE_CC_MIN, C.ENGINE_CC_MAX)
    d.loc[bad_cc, "engine_cc"] = np.nan  # keep the row, forget the bad cc
    report["engine_cc_blanked"] = int(bad_cc.sum())

    d["year"] = d["year"].astype(int)
    d["price"] = d["price"].astype(int)
    before = len(d)
    d = d.drop_duplicates(subset=C.CAT_COLS + ["year", "mileage", "engine_cc", "price"])
    report["dropped"]["duplicates"] = int(before - len(d))

    grp = d.groupby(["make", "model", "year"])["price"]
    med, n = grp.transform("median"), grp.transform("size")
    drop((n >= C.MIN_GROUP_SIZE) & ((d["price"] < C.PRICE_LOW_RATIO * med) | (d["price"] > C.PRICE_HIGH_RATIO * med)),
         "price far from same make+model+year median")

    d = d.assign(source_year=int(source_year))
    report["rows_out"] = int(len(d))
    return d.reset_index(drop=True), report


def main():
    files = sorted(C.RAW_DIR.glob("*.csv"))
    if not files:
        sys.exit(f"No CSV files in {C.RAW_DIR}. Put your raw dataset(s) there.")
    frames = []
    for f in files:
        year = C.SOURCE_YEARS.get(f.name)
        if year is None:
            print(f"\nNOTE {f.name}: not in SOURCE_YEARS, assuming it was collected in {C.DEFAULT_SOURCE_YEAR}. "
                  "If it is older, add it to SOURCE_YEARS in src/config.py.")
        part = pd.read_csv(f, low_memory=False)
        c, rep = clean(part, source_year=year)
        c["source_file"] = f.name
        frames.append(c)
        print(f"\n{f.name} (collected {year or C.DEFAULT_SOURCE_YEAR}): {rep['rows_in']} rows in -> {rep['rows_out']} rows out")
        for reason, n in rep["dropped"].items():
            print(f"   dropped {n:>6}  {reason}")
        print(f"   engine_cc blanked: {rep['engine_cc_blanked']}")
    out = pd.concat(frames, ignore_index=True)
    C.CLEAN_PATH.parent.mkdir(parents=True, exist_ok=True)
    out.to_csv(C.CLEAN_PATH, index=False)
    print(f"\nSaved {len(out)} clean rows to {C.CLEAN_PATH}")
    print(out.groupby(["make", "model"]).size().sort_values(ascending=False).head(10).to_string())


if __name__ == "__main__":
    main()
