"""Shared feature code, used by cleaning, training and serving (so they never disagree)."""
import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import OneHotEncoder

from .config import CAT_COLS, NUM_COLS, REF_YEAR


def norm_text(v):
    if pd.isna(v):
        return "unknown"
    s = " ".join(str(v).strip().lower().split())
    return s or "unknown"


def norm_fuel(v):
    s = norm_text(v)
    for k in ["phev", "petrol", "diesel", "hybrid", "cng", "lpg", "electric"]:
        if k in s:
            return k
    return "unknown" if s == "unknown" else "other"


def norm_transmission(v):
    s = norm_text(v)
    if "auto" in s:
        return "automatic"
    if "man" in s:
        return "manual"
    return "unknown"


def add_features(df, ref_year=None):
    """age = ref_year - model year. Training rows use their own collection year (source_year);
    serving passes ref_year=REF_YEAR (today)."""
    d = df.copy()
    if ref_year is None:
        ref_year = d["source_year"] if "source_year" in d else REF_YEAR
    d["age"] = (ref_year - d["year"]).clip(lower=0)
    d["km_per_year"] = d["mileage"] / d["age"].clip(lower=1)
    return d


def make_preprocessor():
    return ColumnTransformer(
        [
            ("cat", OneHotEncoder(handle_unknown="infrequent_if_exist", min_frequency=3,
                                  sparse_output=False), CAT_COLS),
            ("num", SimpleImputer(strategy="median"), NUM_COLS),
        ]
    )


def anomaly_features(point_model, df, ref_year=None):
    """Two numbers per car: how far the asking price is from the model estimate,
    and how many km it drove per year. Returns (features, estimated_price)."""
    d = add_features(df, ref_year)
    mid = np.expm1(point_model.predict(d[CAT_COLS + NUM_COLS]))
    feats = pd.DataFrame(
        {"price_ratio": d["price"].to_numpy() / mid - 1, "km_per_year": d["km_per_year"].to_numpy()}
    )
    return feats, mid
