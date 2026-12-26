"""Run:  python -m unittest discover -s tests -v   (these tests need no trained models)"""
import unittest
from pathlib import Path

import pandas as pd

from src import config as C
from src.clean_data import clean, map_columns
from src.names import build_index, resolve_names

FIXTURE = Path(__file__).parent / "fixtures" / "sample_hf_format.csv"


class RealFormatCleaning(unittest.TestCase):
    """The fixture is the first rows of the Hugging Face used_cars_pakistan.csv (header kept as is)."""

    @classmethod
    def setUpClass(cls):
        cls.raw = pd.read_csv(FIXTURE)
        cls.clean, cls.report = clean(cls.raw, source_year=2021)

    def test_make_year_and_registered_city_headers_are_recognised(self):
        m = map_columns(self.raw)
        self.assertEqual(m["year"], "Make_Year")
        self.assertEqual(m["city"], "Registered City")
        self.assertEqual(m["engine_cc"], "CC")
        self.assertNotIn("fuel", m)  # this file has no fuel column; it becomes 'unknown'

    def test_float_noise_in_price_is_removed(self):
        passo = self.clean[self.clean["model"] == "passo"].iloc[0]
        self.assertEqual(passo["price"], 1_760_000)

    def test_exact_duplicates_are_collapsed(self):
        self.assertEqual(int((self.clean["model"] == "fortuner").sum()), 1)
        self.assertEqual(self.report["dropped"]["duplicates"], 1)

    def test_old_car_with_150_km_is_dropped_but_new_2021_car_with_5_km_is_kept(self):
        self.assertFalse(((self.clean["model"] == "belta")).any())
        self.assertTrue(((self.clean["make"] == "mg") & (self.clean["mileage"] == 5)).any())
        # a 1990 Mehran with 20 km is also dropped
        self.assertFalse(((self.clean["make"] == "suzuki") & (self.clean["year"] == 1990)).any())

    def test_same_file_collected_in_2026_would_drop_the_5km_2021_car_as_implausible(self):
        c, _ = clean(self.raw, source_year=2026)  # shows why the data year matters
        self.assertFalse(((c["make"] == "mg") & (c["mileage"] == 5)).any())

    def test_bad_engine_size_is_blanked_not_the_row(self):
        alto = self.clean[(self.clean["make"] == "suzuki") & (self.clean["model"] == "alto")].iloc[0]
        self.assertTrue(pd.isna(alto["engine_cc"]))
        self.assertEqual(self.report["engine_cc_blanked"], 1)

    def test_source_year_is_stored(self):
        self.assertTrue((self.clean["source_year"] == 2021).all())

    def test_truncated_model_names_stay_as_in_the_data(self):
        self.assertIn("land", set(self.clean["model"]))   # Land Cruiser
        self.assertIn("wagon", set(self.clean["model"]))  # Wagon R
        self.assertIn("un-registered", set(self.clean["city"]))


class PriceTypoFilter(unittest.TestCase):
    def test_typo_prices_inside_a_big_group_are_dropped(self):
        rows = [dict(Make="Toyota", Model="Corolla", Make_Year=2015, Price=2_400_000 + i * 10_000,
                     Mileage=80_000 + i * 1000, CC=1300, **{"Registered City": "Lahore"}, Transmission="Manual")
                for i in range(10)]
        rows.append(dict(rows[0], Price=242_000, Mileage=99_000))     # typo: missing a zero
        rows.append(dict(rows[0], Price=9_000_000, Mileage=98_000))   # typo: far too high
        out, rep = clean(pd.DataFrame(rows), source_year=2021)
        self.assertEqual(rep["dropped"]["price far from same make+model+year median"], 2)
        self.assertEqual(len(out), 10)

    def test_small_groups_are_left_alone(self):
        rows = [dict(Make="Toyota", Model="Corolla", Make_Year=2015, Price=p, Mileage=80_000 + i,
                     CC=1300, **{"Registered City": "Lahore"}, Transmission="Manual")
                for i, p in enumerate([2_400_000, 2_500_000, 242_000])]
        out, _ = clean(pd.DataFrame(rows), source_year=2021)
        self.assertEqual(len(out), 3)


class NameMatching(unittest.TestCase):
    index = build_index({"toyota|corolla": 700, "toyota|land": 40, "suzuki|wagon": 300, "suzuki|alto": 500,
                         "mercedes|benz": 30, "honda|civic": 600, "suzuki|wagon r": 5})

    def test_exact_match(self):
        self.assertEqual(resolve_names("Honda", "Civic", self.index), ("honda", "civic", True))

    def test_user_typed_more_than_the_data_has(self):
        self.assertEqual(resolve_names("Toyota", "Corolla GLi 1.3", self.index), ("toyota", "corolla", True))
        self.assertEqual(resolve_names("Toyota", "Land Cruiser", self.index), ("toyota", "land", True))
        self.assertEqual(resolve_names("Suzuki", "Alto VXR", self.index), ("suzuki", "alto", True))

    def test_longest_known_name_wins(self):
        self.assertEqual(resolve_names("Suzuki", "Wagon R VXL", self.index), ("suzuki", "wagon r", True))

    def test_user_typed_less_than_the_data_has(self):
        idx = build_index({"suzuki|wagon r": 300, "suzuki|wagon r stingray": 20})
        self.assertEqual(resolve_names("Suzuki", "Wagon", idx), ("suzuki", "wagon r", True))

    def test_make_variants(self):
        self.assertEqual(resolve_names("Mercedes-Benz", "Benz", self.index)[0], "mercedes")
        self.assertEqual(resolve_names("TOYOTA ", "corolla", self.index), ("toyota", "corolla", True))

    def test_unknown_stays_unknown(self):
        self.assertEqual(resolve_names("Zzz", "Nothing", self.index), ("zzz", "nothing", False))
        self.assertEqual(resolve_names("Toyota", "Nothing", self.index), ("toyota", "nothing", False))

    def test_a_prefix_inside_a_word_does_not_match(self):
        self.assertFalse(resolve_names("Honda", "Civics", self.index)[2])  # 'civics' is not 'civic'
        

if __name__ == "__main__":
    unittest.main()
