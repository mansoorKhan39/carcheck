# Run from the repo root (PowerShell). Removes junk and tells you if secrets are about to be committed.
$junk = @("ml-service\.venv","backend\venv","mobile\build","mobile\.dart_tool","mobile_old","backend\src\__pycache__")
foreach ($j in $junk) { if (Test-Path $j) { Remove-Item -Recurse -Force $j; Write-Host "removed $j" } }
# Python files that were copied into the backend by mistake
foreach ($f in "app.py","train.py","features.py","predictor.py","clean_data.py","config.py","make_synthetic.py","__init__.py") {
  $p = "backend\src\$f"; if (Test-Path $p) { Remove-Item -Force $p; Write-Host "removed $p" } }
foreach ($p in "backend\requirements.txt","backend\tests") { if (Test-Path $p) { Remove-Item -Recurse -Force $p; Write-Host "removed $p" } }
if (Test-Path "backend\.env") { Write-Host "OK: backend\.env exists locally (it is git-ignored). Do NOT zip or upload it." }
git status --short | Select-String "\.env$" | ForEach-Object { Write-Host "WARNING: .env is staged: $_" -ForegroundColor Red }
