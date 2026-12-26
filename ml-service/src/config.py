"""All settings in one place so you can explain them in the viva."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "data" / "raw"
CLEAN_PATH = ROOT / "data" / "clean" / "listings.csv"
MODEL_DIR = ROOT / "models"

REF_YEAR = 2026  # car age = REF_YEAR - model year

CAT_COLS = ["make", "model", "city", "fuel", "transmission"]
NUM_COLS = ["age", "mileage", "engine_cc", "km_per_year", "source_year"]

# Raw CSV headers differ between Kaggle datasets. Each canonical column lists
# the header names we accept (after lower-casing and replacing spaces with _).
# If your dataset uses another header, add it to the right list.
ALIASES = {
    "make": ["make", "brand", "company", "manufacturer"],
    "model": ["model", "name", "car_model", "model_name"],
    "year": ["year", "model_year", "make_year", "manufacturing_year"],
    "mileage": ["mileage", "km", "kms", "kilometers", "odometer", "km_driven", "mileage_km"],
    "city": ["registered_city", "registered_in", "registration_city", "city", "location"],
    "fuel": ["fuel", "fuel_type", "engine_type"],
    "transmission": ["transmission", "gear", "transmission_type"],
    "engine_cc": ["engine_cc", "engine_cc_", "engine", "cc", "engine_capacity", "engine_size", "capacity"],
    "price": ["price", "price_pkr", "price_in_pkr", "amount", "asking_price"],
}
REQUIRED = ["make", "model", "year", "mileage", "price"]

# Sanity limits used by cleaning (rows outside are dropped and counted).
PRICE_MIN, PRICE_MAX = 100_000, 100_000_000
MILEAGE_MAX = 1_000_000
YEAR_MIN, YEAR_MAX = 1990, REF_YEAR + 1
ENGINE_CC_MIN, ENGINE_CC_MAX = 600, 6000

# --- Which price model is served ----------------------------------------------------
# "xgboost" (default) or "random_forest" (rollback). Set the PRICE_MODEL environment variable.
DEFAULT_PRICE_MODEL = "xgboost"
XGB_BUNDLE = "xgb_bundle.joblib"
XGB_METRICS = "metrics_xgb.json"
CHEAP_LIMIT = 750_000          # estimates below this: variable-width range, LOW confidence
EXPENSIVE_LIMIT = 10_000_000   # estimates above this (1 crore): LOW confidence

# Price range model: 10th and 90th percentile => intended 80% range.
QUANTILE_LOW, QUANTILE_HIGH = 0.10, 0.90

# Anomaly rules (documented thresholds, used only to explain an anomaly).
ANOMALY_CONTAMINATION = 0.03
PRICE_FAR_BELOW = 0.30          # price 30%+ below the model estimate
LOW_KM_PER_YEAR = 3000          # below this on a car 4+ years old looks suspicious
LOW_KM_MIN_AGE = 4

# Confidence from how many similar cars the model saw (same make + model).
CONF_HIGH_N = 30
CONF_MEDIUM_N = 10

# --- Data age (IMPORTANT) -------------------------------------------------------------
# Prices in a dataset are from the year it was collected. A car's age must be measured at THAT time,
# otherwise old files make every car look older than it was. For each raw file, write the year it was
# collected (usually close to the newest model year in the file; `python -m src.inspect_data <file>` shows it).
# Files not listed here are assumed to be collected in DEFAULT_SOURCE_YEAR (= fresh).
SOURCE_YEARS = {
    "used_cars_pakistan.csv": 2021,   # newest cars in this file are model year 2021
    "pakwheels_used_cars_2026_clean.csv": 2026,   # scraped 2026-09-28 (column scraped_at)
}
DEFAULT_SOURCE_YEAR = REF_YEAR

# --- Extra cleaning rules (our own choices, tune them) ---------------------------------
MIN_PLAUSIBLE_KM = 1000      # a car this old with fewer km than this is almost surely a typo/placeholder
MIN_AGE_FOR_KM_CHECK = 3     # ... "this old" means at least 3 years old at collection time
PRICE_LOW_RATIO = 0.35       # inside a same make+model+year group (8+ cars) drop prices below 35% of the median
PRICE_HIGH_RATIO = 3.0       # ... or above 300% of the median (typos such as 242,000 instead of 2,420,000)
MIN_GROUP_SIZE = 8
