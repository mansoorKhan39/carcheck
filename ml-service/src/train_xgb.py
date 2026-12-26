"""Train the XGBoost price model, its calibrated range and anomaly detector.
Run:  python -m src.clean_data   then   python -m src.train_xgb
The old Random Forest files are not touched (they are the rollback)."""
import json
import sys
from datetime import date

import joblib
import numpy as np
import pandas as pd
import sklearn
import xgboost
from sklearn.ensemble import IsolationForest
from sklearn.model_selection import GroupKFold, GroupShuffleSplit, cross_val_predict
from sklearn.pipeline import Pipeline
from xgboost import XGBRegressor

from . import config as C
from .conformal import price_range
from .features import add_features, make_preprocessor

F = C.CAT_COLS + C.NUM_COLS
SEED, TARGET, MIN_CAL = 2026, 0.80, 100
EDGES = [0, 15e5, 30e5, 50e5, 100e5, 1e12]   # last edge = "no upper limit" (JSON has no infinity)
XGB = dict(random_state=42, subsample=0.8, colsample_bytree=0.8, learning_rate=0.03)


def model(depth, trees):
    return Pipeline([("prep", make_preprocessor()),
                     ("reg", XGBRegressor(max_depth=depth, n_estimators=trees, **XGB))])


def quantile(scores):
    n = len(scores)
    return float(np.sort(scores)[min(int(np.ceil((n + 1) * TARGET)), n) - 1])


def merged_edges(pred):
    """Merge a price band into its neighbour until every band has MIN_CAL calibration cars."""
    edges = list(EDGES)
    while len(edges) > 2:
        n = np.histogram(pred, edges)[0]
        i = int(np.argmin(n))
        if n[i] >= MIN_CAL:
            break
        left = i > 0 and (i == len(n) - 1 or n[i - 1] <= n[i + 1])
        del edges[i if left else i + 1]
    return edges


def split(d, groups, size):
    a, b = next(GroupShuffleSplit(n_splits=1, test_size=size, random_state=SEED).split(d, groups=groups))
    return a, b


def main():
    if not C.CLEAN_PATH.exists():
        sys.exit("Run `python -m src.clean_data` first.")
    df = add_features(pd.read_csv(C.CLEAN_PATH))
    df[C.CAT_COLS] = df[C.CAT_COLS].fillna("unknown").astype(str)
    groups = df.groupby(["make", "model", "year", "city", "mileage"], dropna=False).ngroup()
    dev_i, hold_i = split(df, groups, 0.2)
    dev, hold, gd = df.iloc[dev_i], df.iloc[hold_i], groups.iloc[dev_i]
    a, b = split(dev, gd, 0.25)
    train, cal, gt = dev.iloc[a], dev.iloc[b], gd.iloc[a]
    ylog = np.log1p(train["price"].to_numpy())

    point = model(8, 1000).fit(train[F], ylog)
    oof = cross_val_predict(model(8, 1000), train[F], ylog, cv=GroupKFold(5), groups=gt)
    sigma = model(4, 300).fit(train[F], np.abs(ylog - oof))

    mc = point.predict(cal[F])
    err = np.abs(np.log1p(cal["price"].to_numpy()) - mc)
    edges = merged_edges(np.expm1(mc))
    band = np.digitize(np.expm1(mc), edges[1:-1])
    calibration = {"edges": [float(e) for e in edges],
                   "banded": [quantile(err[band == i]) for i in range(len(edges) - 1)],
                   "n_cal": [int((band == i).sum()) for i in range(len(edges) - 1)],
                   "scaled": quantile(err / np.clip(sigma.predict(cal[F]), 0.02, None))}

    feats = pd.DataFrame({"price_ratio": train["price"].to_numpy() / np.expm1(oof) - 1,
                          "km_per_year": train["km_per_year"].to_numpy()})
    iso = IsolationForest(n_estimators=200, contamination=C.ANOMALY_CONTAMINATION, random_state=42).fit(feats)

    # diagnostics on the holdout (already examined during the experiments, so not a fresh test)
    y = hold["price"].to_numpy()
    mid_log, s = point.predict(hold[F]), sigma.predict(hold[F])
    mid = np.expm1(mid_log)
    lo, hi = np.array([price_range(float(m), lambda v=v: float(v), calibration) for m, v in zip(mid_log, s)]).T
    covered = (y >= lo) & (y <= hi)

    # injected fake anomalies, same recipe as src.train
    sample = hold.sample(frac=0.2, random_state=1)
    half = len(sample) // 2
    cheap, lowkm = sample.iloc[:half].copy(), sample.iloc[half:].copy()
    cheap["price"] = cheap["price"] * 0.45
    lowkm = lowkm[lowkm["age"] >= C.LOW_KM_MIN_AGE].copy()
    lowkm["mileage"] = (lowkm["age"] * 1500).clip(lower=500)
    fake = add_features(pd.concat([cheap, lowkm]).drop(columns=["age", "km_per_year"]))
    ev = pd.concat([hold.drop(index=sample.index), fake])
    truth = np.r_[np.zeros(len(ev) - len(fake)), np.ones(len(fake))] == 1
    ratio = ev["price"].to_numpy() / np.expm1(point.predict(ev[F])) - 1
    forest = iso.predict(pd.DataFrame({"price_ratio": ratio, "km_per_year": ev["km_per_year"].to_numpy()})) == -1
    rules = (ratio <= -C.PRICE_FAR_BELOW) | ((ev["age"].to_numpy() >= C.LOW_KM_MIN_AGE)
                                             & (ev["km_per_year"].to_numpy() < C.LOW_KM_PER_YEAR))

    def pr(p):
        return {"precision": float((p & truth).sum() / max(p.sum(), 1)), "recall": float((p & truth).sum() / truth.sum())}

    meta = {
        "training_date": date.today().isoformat(), "selected_point_model": "xgboost",
        "xgboost_version": xgboost.__version__, "sklearn_version": sklearn.__version__,
        "datasets": sorted(df["source_file"].unique().tolist()),
        "n_train": len(train), "n_calibration": len(cal), "n_holdout": len(hold),
        "price_metrics_on_test": {"xgboost": {
            "mae": float(np.abs(y - mid).mean()), "rmse": float(np.sqrt(((y - mid) ** 2).mean())),
            "mape": float(np.mean(np.abs(y - mid) / y))}},
        "range": {"intended_coverage": TARGET, "real_coverage": float(covered.mean()),
                  "coverage_under_7_5_lakh": float(covered[mid < C.CHEAP_LIMIT].mean()),
                  "n_under_7_5_lakh": int((mid < C.CHEAP_LIMIT).sum()),
                  "mean_width": float((hi - lo).mean()), "median_width": float(np.median(hi - lo)),
                  "note": "diagnostic on a previously examined holdout"},
        "calibration": calibration,
        "anomaly_eval": {"isolation_forest": pr(forest), "rules": pr(rules), "rules_or_forest": pr(rules | forest)},
        "median_km_per_year": float(df["km_per_year"].median()),
        "latest_source_year": int(df["source_year"].max()),
        "model_counts": {f"{m}|{mo}": int(n) for (m, mo), n in df.groupby(["make", "model"]).size().items()},
    }
    C.MODEL_DIR.mkdir(exist_ok=True)
    joblib.dump({"point": point, "sigma": sigma, "anomaly": iso, "calibration": calibration},
                C.MODEL_DIR / C.XGB_BUNDLE, compress=3)
    (C.MODEL_DIR / C.XGB_METRICS).write_text(json.dumps(meta, indent=2))
    print(json.dumps({k: meta[k] for k in ["price_metrics_on_test", "range", "calibration", "anomaly_eval"]}, indent=2))


if __name__ == "__main__":
    main()
