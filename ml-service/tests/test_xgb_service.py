"""Range routing, edge cases, API shape and rollback. Run: python -m unittest discover -s tests -v"""
import itertools
import os
import unittest

import numpy as np

from src import config as C
from src.conformal import price_range

CAL = {"edges": [0, 15e5, 30e5, 50e5, 100e5, 1e12], "banded": [0.25, 0.15, 0.11, 0.12, 0.16], "scaled": 1.5}
CAR = dict(make="Toyota", model="Corolla", year=2018, mileage=60000, city="Lahore",
           fuel="Petrol", transmission="Automatic", engine_cc=1300)


class BandRouting(unittest.TestCase):
    """Needs no trained model: fixed numbers, so every branch is checked."""

    def half_width(self, price, sigma=0.3):
        m = np.log1p(price)
        lo, hi = price_range(m, lambda: sigma, CAL)
        self.assertLessEqual(lo, price)
        self.assertGreaterEqual(hi, price)
        return round(float(np.log1p(hi) - m), 4)

    def test_under_15_lakh(self):
        self.assertEqual(self.half_width(10e5), 0.25)

    def test_15_to_30_lakh(self):
        self.assertEqual(self.half_width(20e5), 0.15)

    def test_30_to_50_lakh(self):
        self.assertEqual(self.half_width(40e5), 0.11)

    def test_50_to_100_lakh(self):
        self.assertEqual(self.half_width(70e5), 0.12)

    def test_over_100_lakh(self):
        self.assertEqual(self.half_width(3e7), 0.16)

    def test_under_7_5_lakh_uses_variable_width(self):
        self.assertEqual(self.half_width(5e5, sigma=0.3), 0.45)
        self.assertEqual(self.half_width(5e5, sigma=-1), 0.03)   # tiny or negative sigma is floored

    def test_switch_point(self):
        self.assertEqual(self.half_width(749_000), 0.45)
        self.assertEqual(self.half_width(751_000), 0.25)


@unittest.skipUnless((C.MODEL_DIR / C.XGB_BUNDLE).exists(), "XGBoost model not trained")
class RealModels(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        from src.predictor import Predictor
        cls.new, cls.old = Predictor(kind="xgboost"), Predictor(kind="random_forest")

    def check(self, r):
        for k in ("fair_low", "fair_mid", "fair_high"):
            self.assertIsInstance(r[k], int)
            self.assertGreaterEqual(r[k], 0)
        self.assertLessEqual(r["fair_low"], r["fair_mid"])
        self.assertLessEqual(r["fair_mid"], r["fair_high"])
        self.assertIn(r["confidence"], ("LOW", "MEDIUM", "HIGH"))
        if r["fair_mid"] < C.CHEAP_LIMIT or r["fair_mid"] > C.EXPENSIVE_LIMIT:
            self.assertEqual(r["confidence"], "LOW")

    def test_one_real_car_in_every_band(self):
        cars = {(0, 7.5e5): ("Suzuki", "Mehran", 1996, 800), (7.5e5, 15e5): ("Suzuki", "Mehran", 2014, 800),
                (15e5, 30e5): ("Suzuki", "Cultus", 2018, 1000), (30e5, 50e5): ("Toyota", "Corolla", 2018, 1300),
                (50e5, 100e5): ("Honda", "Civic", 2022, 1500), (100e5, 1e12): ("Toyota", "Land Cruiser", 2020, 4600)}
        for (low, high), (make, model, year, cc) in cars.items():
            gear = "Manual" if make == "Suzuki" else "Automatic"
            r = self.new.predict({**CAR, "make": make, "model": model, "year": year, "engine_cc": cc, "transmission": gear})
            self.check(r)
            self.assertTrue(low <= r["fair_mid"] < high, (make, model, year, r["fair_mid"]))

    def test_missing_optional_features(self):
        r = self.new.predict(dict(make="Toyota", model="Corolla", year=2018, mileage=60000))
        self.check(r)

    def test_unusual_and_extreme_inputs_keep_bounds_ordered(self):
        names = [("Toyota", "Corolla"), ("Suzuki", "Mehran"), ("Toyota", "Land Cruiser"), ("Zzz", "Nothing"), ("کار", "🚗")]
        for (mk, md), year, km, cc in itertools.product(names, [1990, 2010, 2027], [0, 60000, 1_000_000], [None, 600, 6000]):
            car = dict(make=mk, model=md, year=year, mileage=km, engine_cc=cc, fuel="??", city="nowhere")
            self.check(self.new.predict(car))

    def test_extreme_asking_prices(self):
        for price in (1, 100_000, 100_000_000):
            r = self.new.anomaly({**CAR, "price": price})
            self.assertIsInstance(r["is_anomaly"], bool)
            self.assertTrue(np.isfinite(r["price_ratio"]))

    def test_old_and_new_answers_have_the_same_shape(self):
        for call in ("predict", "anomaly"):
            a = getattr(self.old, call)({**CAR, "price": 4_000_000})
            b = getattr(self.new, call)({**CAR, "price": 4_000_000})
            self.assertEqual({k: type(v) for k, v in a.items() if k != "reasons"},
                             {k: type(v) for k, v in b.items() if k != "reasons"})

    def test_environment_variable_switches_model(self):
        from src.predictor import Predictor
        before = os.environ.get("PRICE_MODEL")
        try:
            os.environ["PRICE_MODEL"] = "random_forest"
            self.assertEqual(Predictor().kind, "random_forest")
            os.environ.pop("PRICE_MODEL")
            self.assertEqual(Predictor().kind, "xgboost")
            os.environ["PRICE_MODEL"] = "typo"
            self.assertRaises(ValueError, Predictor)
        finally:
            os.environ.pop("PRICE_MODEL", None)
            if before is not None:
                os.environ["PRICE_MODEL"] = before


@unittest.skipUnless((C.MODEL_DIR / C.XGB_BUNDLE).exists(), "XGBoost model not trained")
class Api(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        try:
            from fastapi.testclient import TestClient
        except (ImportError, RuntimeError):
            raise unittest.SkipTest("pip install httpx to run API tests")
        from src.app import app
        cls.c = TestClient(app)

    def test_endpoints(self):
        self.assertTrue(self.c.get("/health").json()["models_loaded"])
        self.assertEqual(self.c.get("/metrics").status_code, 200)
        self.assertEqual(self.c.post("/predict", json=CAR).status_code, 200)
        self.assertEqual(self.c.post("/anomaly", json={**CAR, "price": 4_000_000}).status_code, 200)

    def test_bad_requests_are_still_rejected(self):
        for bad in ({"year": 1900}, {"mileage": -1}, {"engine_cc": 100}, {"make": ""}):
            self.assertEqual(self.c.post("/predict", json={**CAR, **bad}).status_code, 422, bad)


if __name__ == "__main__":
    unittest.main()
