# Starts the ML service, the backend and the app (Chrome). Run with:  run.cmd
$root = $PSScriptRoot

Start-Process powershell -ArgumentList '-NoExit', '-Command', "`$host.UI.RawUI.WindowTitle='CarCheck ML'; Set-Location '$root\ml-service'; .\.venv\Scripts\python.exe -m uvicorn src.app:app --port 8000"
Start-Process powershell -ArgumentList '-NoExit', '-Command', "`$host.UI.RawUI.WindowTitle='CarCheck API'; Set-Location '$root\backend'; npm run dev"

Write-Host 'Waiting for the servers...'
$ok = $false
for ($i = 0; $i -lt 45; $i++) {
  Start-Sleep -Seconds 2
  try {
    $a = Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost:8000/health' -TimeoutSec 15
    $b = Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost:4000/api/v1/health' -TimeoutSec 20
    if ($a.StatusCode -eq 200 -and $b.StatusCode -eq 200) { $ok = $true; break }
  } catch { }
}
if (-not $ok) { Write-Host 'Servers did not answer in 2 minutes. Look at the two new windows for the error (usually the MongoDB URI).' -ForegroundColor Red; exit 1 }
Write-Host 'Both servers are up. Starting the app in Chrome...' -ForegroundColor Green
Set-Location "$root\mobile"
flutter run -d chrome --no-web-resources-cdn --dart-define=API_BASE=http://localhost:4000/api/v1
