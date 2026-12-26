# Switch back to Random Forest
Set the environment variable PRICE_MODEL=random_forest and restart the ML service.

- Render: carcheck-ml service > Environment > add PRICE_MODEL = random_forest > save and redeploy.
- Windows (PowerShell, inside ml-service):
      $env:PRICE_MODEL="random_forest"; .\.venv\Scripts\python.exe -m uvicorn src.app:app --port 8000

To return to XGBoost, remove the variable (or set it to xgboost) and restart.
No code or files need to change. The old .joblib files and metrics.json are untouched.

# Install the new library once (inside ml-service)
    .\.venv\Scripts\python.exe -m pip install -r requirements.txt
