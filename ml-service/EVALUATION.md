# XGBoost price model: evaluation

## What is served
- Price: XGBoost (depth 8, 1000 trees, learning rate 0.03), trained on 6,141 cars.
- Range: calibrated on 2,055 other cars. Under 7.5 lakh: variable width. Otherwise: one width per predicted-price band.
- Confidence: forced LOW under 7.5 lakh and above 1 crore. Otherwise the old count rule.

## Development estimates (3 x grouped 5-fold CV, 8,196 cars)
| Predicted price (lakh) | Cars | Coverage | Mean width | Median width |
|---|---|---|---|---|
| All | 8196 | 80.0% | 14.24 | 8.49 |
| under 7.5 | 213 | 79.5% | 3.85 | 3.38 |
| 7.5-15 | 959 | 81.7% | 5.35 | 5.24 |
| 15-30 | 2272 | 79.7% | 7.21 | 7.30 |
| 30-50 | 2376 | 79.5% | 8.84 | 8.71 |
| 50-100 | 1763 | 80.2% | 15.42 | 14.72 |
| 100+ | 610 | 79.8% | 75.55 | 58.24 |
The under-7.5 rule was chosen after seeing these folds, so its figure is slightly optimistic.

## Old holdout, 2,057 cars (diagnostic only, examined before)
- XGBoost as shipped: MAE 5.76 lakh, RMSE 23.80 lakh, coverage 81.0%, under 7.5 lakh 76.2% (63 cars).
- Random Forest trained on all 8,196 development cars: MAE 6.05 lakh.

## Old vs new on 1,500 dataset rows (behaviour, not accuracy)
See models/old_vs_new.json. Median estimate difference 3.2%, 90th percentile 11.1%.
Verdict changed for 200 cars (13%). LOW confidence went from 79 to 212 cars.

## Anomaly check (injected fake cases)
Isolation Forest recall 0.30, rules 0.99, both together 1.00 (precision 0.75).

## Limits
- 80% is a target measured on this dataset, not a promise for any car or for future prices.
- Next validation: newly scraped PakWheels listings, scored before any retraining.
- Unrealistic input is not rejected. Example: a 1996 Mehran entered as Automatic is priced far above Manual,
  with HIGH confidence, in both models.
