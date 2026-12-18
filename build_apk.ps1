# Builds the APK. Run with:  build_apk.cmd
# By default the APK talks to your deployed backend on Vercel, so it works on any network and your laptop can be off.
param([string]$ApiBase = 'https://backend-tau-six-16.vercel.app/api/v1')
$root = $PSScriptRoot
Write-Host "Building with API_BASE=$ApiBase" -ForegroundColor Cyan

Set-Location "$root\mobile"
flutter build apk --release --dart-define=API_BASE=$ApiBase
if ($LASTEXITCODE -ne 0) { Write-Host 'Build failed. Send me the red error lines.' -ForegroundColor Red; exit 1 }
Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' "$root\CarCheck-PK.apk" -Force
Write-Host "`nDone: $root\CarCheck-PK.apk  (copy it to the phone and install)" -ForegroundColor Green
