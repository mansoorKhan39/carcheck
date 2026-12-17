# CarCheck PK ML service (Phase 2)

## Setup (Windows)
    python -m venv .venv
    .venv\Scripts\activate
    pip install -r requirements.txt

## Pipeline
1. Put your real raw CSV(s) in `data/raw/`
1b. Check each file first: `python -m src.inspect_data data/raw/<file>.csv` (shows recognised columns, what cleaning drops, how old the data is)
1c. Add each file's collection year to `SOURCE_YEARS` in `src/config.py` (data age matters: old file = old prices)
2. `python -m src.clean_data`   -> data/clean/listings.csv (prints what was dropped and why)
3. `python -m src.train`        -> models/*.joblib + models/metrics.json
4. `python -m unittest discover -s tests -v`
5. `uvicorn src.app:app --reload --port 8000`  -> http://localhost:8000/docs

## Test without real data (FAKE data, pipeline check only)
    python -m src.make_synthetic
Then run steps 2-5. Never report metrics from fake data. Delete data/raw/synthetic_demo.csv before real training.

## Endpoints
- GET  /health
- GET  /metrics
- POST /predict   {make, model, year, mileage, city?, fuel?, transmission?, engine_cc?}
- POST /anomaly   same fields + price

Set env ML_API_KEY to require header `X-ML-KEY` (so only our Node API can call it).

## Important
- Train and serve with the SAME scikit-learn version (joblib files are version-specific).
- All thresholds (anomaly rules, confidence levels) are in src/config.py. They are our own choices, not scientific constants.

## Datasets
See the chat answer for download links. Never mix files without setting SOURCE_YEARS; the model learns the price level of each
year from `source_year` and answers in the price level of the newest file.
