# Builds the APK. Run with:  build_apk.cmd
# The phone must reach the backend. Default: your laptop on the same Wi-Fi (run.cmd must be running while you use the app).
param([string]$ApiBase = '')
$root = $PSScriptRoot

if (-not $ApiBase) {
  $ips = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }
  $pick = $ips | Where-Object { $_.IPAddress -like '192.168.*' } | Select-Object -First 1
  if (-not $pick) { $pick = $ips | Select-Object -First 1 }
  $guess = "http://$($pick.IPAddress):4000/api/v1"
  $in = Read-Host "Server address for the phone [$guess] (Enter to accept, or type your https deployed URL)"
  if ($in) { $ApiBase = $in.Trim() } else { $ApiBase = $guess }
}
Write-Host "Building with API_BASE=$ApiBase" -ForegroundColor Cyan

try {
  New-NetFirewallRule -DisplayName 'CarCheck API 4000' -Direction Inbound -Protocol TCP -LocalPort 4000 -Action Allow -Profile Private -ErrorAction Stop | Out-Null
  Write-Host 'Firewall: port 4000 opened for private networks.'
} catch { Write-Host 'Firewall rule not added (needs Administrator, or it already exists). If the phone cannot connect, allow Node.js in Windows Firewall.' -ForegroundColor Yellow }

Set-Location "$root\mobile"
flutter build apk --release --dart-define=API_BASE=$ApiBase
if ($LASTEXITCODE -ne 0) { Write-Host 'Build failed. Send me the red error lines.' -ForegroundColor Red; exit 1 }
Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' "$root\CarCheck-PK.apk" -Force
Write-Host "`nDone: $root\CarCheck-PK.apk  (copy it to the phone and install)" -ForegroundColor Green
