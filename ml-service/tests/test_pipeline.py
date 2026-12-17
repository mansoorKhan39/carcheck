"""Run:  python -m unittest discover -s tests -v
Cleaning tests need nothing. Predictor tests need trained models (python -m src.train)."""
import unittest

from src import config as C
from src.clean_data import parse_number, parse_price


class CleaningTests(unittest.TestCase):
    def test_price_formats(self):
        self.assertEqual(parse_price("PKR 32.5 lakh"), 3_250_000)
        self.assertEqual(parse_price("3,250,000"), 3_250_000)
        self.assertEqual(parse_price("1.2 crore"), 12_000_000)
        self.assertEqual(parse_price(2_500_000), 2_500_000)
        self.assertTrue(parse_price("call for price") != parse_price("call for price"))  # NaN

    def test_numbers(self):
        self.assertEqual(parse_number("45,000 km"), 45_000)
        self.assertEqual(parse_number("1300 cc"), 1300)


@unittest.skipUnless((C.MODEL_DIR / "metrics.json").exists(), "models not trained")
class PredictorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        from src.predictor import Predictor
        cls.p = Predictor()
        cls.car = dict(make="Toyota", model="Corolla", year=2018, mileage=60000,
                       city="Lahore", fuel="Petrol", transmission="Automatic", engine_cc=1300)

    def test_listing_style_names_match_the_training_names(self):
        a = self.p.predict(self.car)
        b = self.p.predict({**self.car, "model": "Corolla GLi 1.3 VVTi"})
        self.assertEqual(b["matched_model"], "corolla")
        self.assertEqual(a["fair_mid"], b["fair_mid"])
        self.assertTrue(b["known_model"])

    def test_range_is_ordered(self):
        r = self.p.predict(self.car)
        self.assertLessEqual(r["fair_low"], r["fair_mid"])
        self.assertLessEqual(r["fair_mid"], r["fair_high"])

    def test_older_car_is_cheaper(self):
        new = self.p.predict(self.car)["fair_mid"]
        old = self.p.predict({**self.car, "year": 2010})["fair_mid"]
        self.assertLess(old, new)

    def test_unknown_model_is_low_confidence(self):
        r = self.p.predict({**self.car, "make": "Zzz", "model": "Nothing"})
        self.assertEqual(r["confidence"], "LOW")
        self.assertFalse(r["known_model"])

    def test_very_cheap_listing_is_flagged_with_real_evidence(self):
        mid = self.p.predict(self.car)["fair_mid"]
        r = self.p.anomaly({**self.car, "price": int(mid * 0.4)})
        codes = [x["code"] for x in r["reasons"]]
        self.assertIn("PRICE_FAR_BELOW_RANGE", codes)
        self.assertIn("below", r["reasons"][0]["evidence"])

    def test_fair_listing_not_flagged_by_rules(self):
        mid = self.p.predict(self.car)["fair_mid"]
        r = self.p.anomaly({**self.car, "price": mid})
        self.assertEqual(r["reasons"], [])

    def test_too_low_mileage_flagged(self):
        mid = self.p.predict({**self.car, "mileage": 8000})["fair_mid"]
        r = self.p.anomaly({**self.car, "mileage": 8000, "price": mid})
        self.assertIn("MILEAGE_TOO_LOW_FOR_AGE", [x["code"] for x in r["reasons"]])


if __name__ == "__main__":
    unittest.main()
