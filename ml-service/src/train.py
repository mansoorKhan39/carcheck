"""Step 2: train price model, price-range models and anomaly detector.
Run:  python -m src.train
Needs data/clean/listings.csv (made by src.clean_data)."""
import json
import sys
from datetime import date

import joblib
import numpy as np
import pandas as pd
import sklearn
from sklearn.base import clone
from sklearn.ensemble import GradientBoostingRegressor, IsolationForest, RandomForestRegressor
from sklearn.metrics import mean_absolute_error, mean_absolute_percentage_error, r2_score
from sklearn.model_selection import cross_val_predict, train_test_split
from sklearn.pipeline import Pipeline

from . import config as C
from .features import add_features, anomaly_features, make_preprocessor

FEATURES = C.CAT_COLS + C.NUM_COLS


def scores(y, p):
    return {"mae": float(mean_absolute_error(y, p)),
            "mape": float(mean_absolute_percentage_error(y, p)),
            "r2": float(r2_score(y, p))}


def pipe(reg):
    return Pipeline([("prep", make_preprocessor()), ("reg", reg)])


def main():
    if not C.CLEAN_PATH.exists():
        sys.exit("Run `python -m src.clean_data` first.")
    df = pd.read_csv(C.CLEAN_PATH)
    if "source_year" not in df:  # clean file made by an older version
        df["source_year"] = C.REF_YEAR
    df = add_features(df)
    for col in C.CAT_COLS:
        df[col] = df[col].fillna("unknown").astype(str)
    train, test = train_test_split(df, test_size=0.2, random_state=42)
    Xtr, Xte = train[FEATURES], test[FEATURES]
    ytr_log = np.log1p(train["price"])
    yte = test["price"].to_numpy()
    print(f"train rows: {len(train)}   test rows: {len(test)}")

    # --- ML-01: baseline vs Gradient Boosting vs Random Forest ---
    med = train.groupby(["make", "model"])["price"].median()
    glob = train["price"].median()
    base_pred = [med.get((m, mo), glob) for m, mo in zip(test["make"], test["model"])]
    results = {"baseline_median": scores(yte, base_pred)}

    candidates = {
        "gradient_boosting": pipe(GradientBoostingRegressor(
            n_estimators=300, max_depth=3, learning_rate=0.08, random_state=42)),
        "random_forest": pipe(RandomForestRegressor(
            n_estimators=300, min_samples_leaf=2, n_jobs=-1, random_state=42)),
    }
    fitted = {}
    for name, model in candidates.items():
        model.fit(Xtr, ytr_log)
        fitted[name] = model
        results[name] = scores(yte, np.expm1(model.predict(Xte)))
    best = min(candidates, key=lambda n: results[n]["mae"])
    point = fitted[best]
    for name, r in results.items():
        print(f"{name:18s} MAE {r['mae']:>12,.0f}  MAPE {r['mape']*100:5.1f}%  R2 {r['r2']:.3f}")
    print(f"selected point model: {best} (lowest MAE)")

    # --- ML-02: quantile models -> price range, then measure REAL coverage ---
    q_low = pipe(GradientBoostingRegressor(loss="quantile", alpha=C.QUANTILE_LOW,
                                           n_estimators=200, max_depth=3, random_state=42))
    q_high = pipe(GradientBoostingRegressor(loss="quantile", alpha=C.QUANTILE_HIGH,
                                            n_estimators=200, max_depth=3, random_state=42))
    q_low.fit(Xtr, ytr_log)
    q_high.fit(Xtr, ytr_log)
    lo = np.expm1(q_low.predict(Xte))
    hi = np.expm1(q_high.predict(Xte))
    lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
    coverage = float(np.mean((yte >= lo) & (yte <= hi)))
    intended = C.QUANTILE_HIGH - C.QUANTILE_LOW
    print(f"price range: intended {intended*100:.0f}% coverage, real coverage on test = {coverage*100:.1f}%")

    # --- ML-03: Isolation Forest on out-of-fold price residual + km/year ---
    oof = cross_val_predict(clone(point), Xtr, ytr_log, cv=5)
    train_feats = pd.DataFrame({
        "price_ratio": train["price"].to_numpy() / np.expm1(oof) - 1,
        "km_per_year": train["km_per_year"].to_numpy(),
    })
    iso = IsolationForest(n_estimators=200, contamination=C.ANOMALY_CONTAMINATION, random_state=42)
    iso.fit(train_feats)

    # evaluate by INJECTING fake anomalies into test rows (labels are known)
    sample = test.sample(frac=0.2, random_state=1)
    half = len(sample) // 2
    cheap = sample.iloc[:half].copy()
    cheap["price"] = cheap["price"] * 0.45                      # price far too low
    lowkm = sample.iloc[half:].copy()
    lowkm = lowkm[lowkm["age"] >= C.LOW_KM_MIN_AGE].copy()
    lowkm["mileage"] = (lowkm["age"] * 1500).clip(lower=500)    # mileage too low for age
    injected = add_features(pd.concat([cheap, lowkm]).drop(columns=["age", "km_per_year"]))
    normal = test.drop(index=sample.index)
    ev = pd.concat([normal.assign(label=0), injected.assign(label=1)])
    feats, _ = anomaly_features(point, ev.drop(columns=["label"]))
    flagged = iso.predict(feats) == -1
    y_true = ev["label"].to_numpy() == 1
    def pr(pred):
        tp = int(np.sum(pred & y_true)); fp = int(np.sum(pred & ~y_true)); fn = int(np.sum(~pred & y_true))
        return (tp / (tp + fp) if tp + fp else 0.0), (tp / (tp + fn) if tp + fn else 0.0)

    # the app's verdict also uses fixed rules (price 30%+ below estimate, very low km/year), so measure them too
    rules = ((feats["price_ratio"].to_numpy() <= -C.PRICE_FAR_BELOW)
             | ((ev["age"].to_numpy() >= C.LOW_KM_MIN_AGE) & (feats["km_per_year"].to_numpy() < C.LOW_KM_PER_YEAR)))
    anomaly_eval = {}
    for name, pred in [("isolation_forest", flagged), ("rules", rules), ("rules_or_forest", rules | flagged)]:
        precision, recall = pr(pred)
        anomaly_eval[name] = {"precision": precision, "recall": recall}
        print(f"anomaly {name:16s} precision {precision:.2f}  recall {recall:.2f}")
    print(f"   (normal test rows {len(normal)}, injected fake anomalies {int(y_true.sum())})")

    # --- save everything ---
    C.MODEL_DIR.mkdir(exist_ok=True)
    joblib.dump(point, C.MODEL_DIR / "price_model.joblib", compress=3)
    joblib.dump(q_low, C.MODEL_DIR / "price_low.joblib", compress=3)
    joblib.dump(q_high, C.MODEL_DIR / "price_high.joblib", compress=3)
    joblib.dump(iso, C.MODEL_DIR / "anomaly.joblib", compress=3)
    counts = df.groupby(["make", "model"]).size()
    meta = {
        "training_date": date.today().isoformat(),
        "sklearn_version": sklearn.__version__,
        "datasets": sorted(df["source_file"].unique().tolist()) if "source_file" in df else [],
        "n_train": int(len(train)), "n_test": int(len(test)),
        "selected_point_model": best,
        "price_metrics_on_test": results,
        "range": {"intended_coverage": intended, "real_coverage": coverage},
        "anomaly_eval": {**anomaly_eval,
                         "note": "evaluated with synthetic injected anomalies (price x0.45, km cut), not real fraud"},
        "median_km_per_year": float(df["km_per_year"].median()),
        "latest_source_year": int(df["source_year"].max()),
        "source_years": ({k: int(v) for k, v in df.groupby("source_file")["source_year"].first().items()}
                         if "source_file" in df else {}),
        "model_counts": {f"{m}|{mo}": int(n) for (m, mo), n in counts.items()},
    }
    (C.MODEL_DIR / "metrics.json").write_text(json.dumps(meta, indent=2))
    print(f"\nSaved models and metrics.json to {C.MODEL_DIR}")


if __name__ == "__main__":
    main()
