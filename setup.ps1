# One-time setup. Run with:  setup.cmd
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Set-Location $root

$script:missing = $false
function Need($cmd, $hint) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { Write-Host "MISSING: $cmd  ->  $hint" -ForegroundColor Red; $script:missing = $true }
}
Need 'python'  'install Python 3.10+ from python.org (tick "Add to PATH")'
Need 'node'    'install Node.js 18+ from nodejs.org'
Need 'flutter' 'install Flutter and add it to PATH'
if ($script:missing) { exit 1 }

Write-Host "`n[1/5] ML service" -ForegroundColor Cyan
Set-Location "$root\ml-service"
if (-not (Test-Path '.venv\Scripts\python.exe')) { python -m venv .venv }
& .\.venv\Scripts\python.exe -m pip install -q -r requirements.txt
if ($LASTEXITCODE -ne 0) { throw 'pip install failed' }
if (-not (Test-Path 'models\price_model.joblib')) {
  Write-Host 'No trained models found: training now (needs the dataset CSV in data\raw)...'
  & .\.venv\Scripts\python.exe -m src.clean_data
  & .\.venv\Scripts\python.exe -m src.train
}

Write-Host "`n[2/5] Backend packages" -ForegroundColor Cyan
Set-Location "$root\backend"
npm install --no-audit --no-fund
if ($LASTEXITCODE -ne 0) { throw 'npm install failed' }

Write-Host "`n[3/5] Backend .env" -ForegroundColor Cyan
$envPath = "$root\backend\.env"
$old = @{}
if (Test-Path $envPath) {
  foreach ($l in Get-Content $envPath) { if ($l -match '^\s*([A-Z_]+)\s*=\s*(.*)$') { $old[$Matches[1]] = $Matches[2].Trim() } }
}
$mongo = $old['MONGODB_URI']
if ($mongo) {
  $in = Read-Host 'MongoDB URI found. Press Enter to keep it, or paste a new one'
  if ($in) { $mongo = $in.Trim() }
} else {
  $mongo = (Read-Host 'Paste your MongoDB Atlas connection string (mongodb+srv://...)').Trim()
}
$gem = $old['GEMINI_API_KEY']
if ($gem) {
  $in = Read-Host 'Gemini key found. Press Enter to keep it, or paste a new one'
  if ($in) { $gem = $in.Trim() }
} else {
  $gem = (Read-Host 'Paste your Gemini API key (just press Enter to run without AI)').Trim()
}
$bytes = New-Object byte[] 48
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$jwt = ([Convert]::ToBase64String($bytes)) -replace '[+/=]', ''   # always a fresh secret
$dns = $old['DNS_SERVERS']; if (-not $dns) { $dns = '8.8.8.8,1.1.1.1' }
$provider = ''; $model = ''
if ($gem) {
  $provider = 'gemini'
  $model = $old['LLM_MODEL']; if (-not $model) { $model = 'gemini-3.5-flash-lite' }
}
@(
  "MONGODB_URI=$mongo",
  "JWT_SECRET=$jwt",
  'PORT=4000',
  'ML_SERVICE_URL=http://localhost:8000',
  'ML_API_KEY=',
  "LLM_PROVIDER=$provider",
  "LLM_MODEL=$model",
  'GROQ_API_KEY=',
  "GEMINI_API_KEY=$gem",
  "DNS_SERVERS=$dns"
) | Set-Content -Path $envPath -Encoding ascii
Write-Host 'backend\.env written.'

Write-Host "`n[4/5] Load data into MongoDB" -ForegroundColor Cyan
Set-Location "$root\backend"
node scripts/import-listings.js ../ml-service/data/clean/listings.csv --reset
if ($LASTEXITCODE -ne 0) { Write-Host 'WARNING: listing import failed. Check the MongoDB URI and that Atlas allows your IP (Network Access).' -ForegroundColor Yellow }
node scripts/seed-knowledge.js src/data/knowledge-template.json
if ($LASTEXITCODE -ne 0) { Write-Host 'WARNING: knowledge seed failed (same cause as above).' -ForegroundColor Yellow }

Write-Host "`n[5/5] Flutter packages" -ForegroundColor Cyan
Set-Location "$root\mobile"
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }

Set-Location $root
Write-Host "`nSetup finished. Next:  run.cmd" -ForegroundColor Green
