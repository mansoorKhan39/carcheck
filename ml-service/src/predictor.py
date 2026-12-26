"""Loads the trained models and answers questions. No web code here, so it is easy to test."""
import json
import os
from pathlib import Path

import joblib
import numpy as np
import pandas as pd

from . import config as C
from .conformal import price_range
from .features import add_features, anomaly_features, norm_fuel, norm_text, norm_transmission
from .names import build_index, resolve_names


def _round10k(x):
    return int(round(float(x) / 10_000) * 10_000)


class Predictor:
    def __init__(self, model_dir=C.MODEL_DIR, kind=None):
        d = Path(model_dir)
        self.kind = (kind or os.getenv("PRICE_MODEL") or C.DEFAULT_PRICE_MODEL).strip().lower()
        if self.kind == "xgboost":
            b = joblib.load(d / C.XGB_BUNDLE)
            self.point, self.sigma, self.iso, self.calibration = b["point"], b["sigma"], b["anomaly"], b["calibration"]
            self.meta = json.loads((d / C.XGB_METRICS).read_text())
        elif self.kind == "random_forest":
            self.point = joblib.load(d / "price_model.joblib")
            self.low = joblib.load(d / "price_low.joblib")
            self.high = joblib.load(d / "price_high.joblib")
            self.iso = joblib.load(d / "anomaly.joblib")
            self.meta = json.loads((d / "metrics.json").read_text())
        else:
            raise ValueError(f"PRICE_MODEL must be 'xgboost' or 'random_forest', not '{self.kind}'")
        self.index = build_index(self.meta["model_counts"])

    def _frame(self, car):
        make, model, _ = resolve_names(car["make"], car["model"], self.index)  # "Wagon R" -> "wagon"
        row = {
            "make": make, "model": model,
            "year": int(car["year"]), "mileage": float(car["mileage"]),
            "city": norm_text(car.get("city")), "fuel": norm_fuel(car.get("fuel")),
            "transmission": norm_transmission(car.get("transmission")),
            "engine_cc": car.get("engine_cc") if car.get("engine_cc") else np.nan,
            "source_year": self.meta.get("latest_source_year", C.REF_YEAR),  # answer in the newest data's price level
        }
        if car.get("price"):
            row["price"] = float(car["price"])
        return add_features(pd.DataFrame([row]), ref_year=C.REF_YEAR)  # age as of today

    def _confidence(self, n):
        if n >= C.CONF_HIGH_N:
            return "HIGH"
        if n >= C.CONF_MEDIUM_N:
            return "MEDIUM"
        return "LOW"

    def predict(self, car):
        d = self._frame(car)
        X = d[C.CAT_COLS + C.NUM_COLS]
        mid_log = self.point.predict(X)
        mid = float(np.expm1(mid_log)[0])
        if self.kind == "xgboost":
            lo, hi = price_range(float(mid_log[0]), lambda: float(self.sigma.predict(X)[0]), self.calibration)
        else:
            lo = float(np.expm1(self.low.predict(X))[0])
            hi = float(np.expm1(self.high.predict(X))[0])
        lo, hi = min(lo, mid, hi), max(hi, mid, lo)
        n = self.meta["model_counts"].get(f"{d['make'][0]}|{d['model'][0]}", 0)
        confidence = self._confidence(n)
        shown = _round10k(mid)   # the same number the app uses to explain the LOW label
        if self.kind == "xgboost" and (shown < C.CHEAP_LIMIT or shown > C.EXPENSIVE_LIMIT):
            confidence = "LOW"
        return {
            "fair_low": _round10k(lo), "fair_mid": shown, "fair_high": _round10k(hi),
            "confidence": confidence,
            "matched_make": d["make"][0], "matched_model": d["model"][0],
            "comparable_count": n,
            "known_model": n > 0,
            "trained_on": self.meta["training_date"],
        }

    def anomaly(self, car):
        d = self._frame(car)
        feats, mid = anomaly_features(self.point, d, ref_year=C.REF_YEAR)
        ratio = float(feats["price_ratio"][0])
        kmpy = float(feats["km_per_year"][0])
        age = int(d["age"][0])
        pred = self.predict(car)
        reasons = []
        if ratio <= -C.PRICE_FAR_BELOW:
            reasons.append({
                "code": "PRICE_FAR_BELOW_RANGE", "severity": "HIGH",
                "evidence": (f"Asking price PKR {int(car['price']):,} is {abs(ratio)*100:.0f}% below the "
                             f"estimate PKR {pred['fair_mid']:,} (range {pred['fair_low']:,}"
                             f" to {pred['fair_high']:,}), based on {pred['comparable_count']} similar listings."),
            })
        if age >= C.LOW_KM_MIN_AGE and kmpy < C.LOW_KM_PER_YEAR:
            reasons.append({
                "code": "MILEAGE_TOO_LOW_FOR_AGE", "severity": "MEDIUM",
                "evidence": (f"{int(car['mileage']):,} km over {age} years is {kmpy:,.0f} km/year; "
                             f"the typical car in the training data drives "
                             f"{self.meta['median_km_per_year']:,.0f} km/year."),
            })
        return {
            "is_anomaly": bool(self.iso.predict(feats)[0] == -1),
            "anomaly_score": float(self.iso.decision_function(feats)[0]),
            "price_ratio": ratio,
            "km_per_year": kmpy,
            "reasons": reasons,
            "fair_low": pred["fair_low"], "fair_mid": pred["fair_mid"], "fair_high": pred["fair_high"],
            "confidence": pred["confidence"],
        }
