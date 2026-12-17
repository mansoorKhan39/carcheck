"""FAKE data generator. ONLY to test that the pipeline runs end to end.
Never report metrics from this data as real results.
Run:  python -m src.make_synthetic"""
import numpy as np
import pandas as pd

from .config import RAW_DIR, REF_YEAR

# (make, model, engine_cc, rough new price PKR)
CARS = [
    ("Suzuki", "Alto", 660, 1_900_000), ("Suzuki", "Cultus", 1000, 2_800_000),
    ("Suzuki", "Wagon R", 1000, 2_400_000), ("Toyota", "Corolla", 1300, 5_000_000),
    ("Toyota", "Corolla", 1600, 5_600_000), ("Toyota", "Yaris", 1300, 4_500_000),
    ("Honda", "Civic", 1800, 6_500_000), ("Honda", "City", 1300, 4_200_000),
    ("Kia", "Sportage", 2000, 8_000_000), ("Hyundai", "Tucson", 2000, 7_500_000),
    ("Daihatsu", "Mira", 660, 1_600_000),
]
CITY_FACTOR = {"Lahore": 1.0, "Karachi": 0.98, "Islamabad": 1.04, "Rawalpindi": 1.0, "Peshawar": 0.96}


def main(n=4000, seed=7):
    rng = np.random.default_rng(seed)
    rows = []
    for _ in range(n):
        make, model, cc, base = CARS[rng.integers(len(CARS))]
        year = int(rng.integers(2005, REF_YEAR + 1))
        age = REF_YEAR - year
        km = int(np.clip(rng.normal(12000, 4000) * max(age, 0.5), 500, 400_000))
        city = rng.choice(list(CITY_FACTOR))
        auto = rng.random() < 0.4
        price = base * (0.9 ** age) * (1 - 0.18 * min(km / 300_000, 1)) * CITY_FACTOR[city]
        price *= 1.08 if auto else 1.0
        price *= float(np.exp(rng.normal(0, 0.08)))
        price = int(round(price, -4))
        # messy formats on purpose, to test the cleaning code
        price_txt = f"PKR {price / 1e5:.1f} lakh" if rng.random() < 0.3 else f"{price:,}"
        rows.append({
            "Brand": make, "Model": model, "Model Year": year, "Mileage": f"{km:,} km",
            "City": city, "Fuel Type": rng.choice(["Petrol", "Petrol", "Hybrid", "CNG"]),
            "Transmission": "Automatic" if auto else "Manual", "Engine": f"{cc} cc", "Price": price_txt,
        })
    df = pd.DataFrame(rows)
    df = pd.concat([df, df.head(40)], ignore_index=True)  # duplicates to test de-duplication
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    out = RAW_DIR / "synthetic_demo.csv"
    df.to_csv(out, index=False)
    print(f"Wrote {len(df)} FAKE rows to {out}")


if __name__ == "__main__":
    main()
