# Deploy CarCheck PK (free tiers)

Order matters: ML service -> backend -> app.

## 0. Before anything
- Rotate the MongoDB password (Atlas -> Database Access) and generate a new JWT_SECRET. The old ones were shared in a zip.
- Run `tools\clean_repo.ps1`, then push the repo to GitHub (models are committed, the dataset is not).

## 1. ML service (Render, free)
- Render -> New -> Blueprint -> pick the repo (it reads `render.yaml`).
- After deploy, copy the service URL and the generated `ML_API_KEY` value.
- Check `<url>/health`. The first call after idle takes ~50 s (free tier sleeps).

## 2. Backend (Vercel, free)
- Vercel -> New Project -> same repo -> Root Directory: `backend`.
- Environment variables: MONGODB_URI, JWT_SECRET, ML_SERVICE_URL (the Render URL), ML_API_KEY (from Render),
  LLM_PROVIDER=gemini, LLM_MODEL (a Gemini model that accepts images), GEMINI_API_KEY.
- Atlas -> Network Access -> allow 0.0.0.0/0 (Vercel IPs change).
- Check `https://<app>.vercel.app/api/v1/health`.

## 3. App
- Android build: `flutter build apk --dart-define=API_BASE=https://<app>.vercel.app/api/v1`
- Remove `android:usesCleartextTraffic="true"` from AndroidManifest.xml (the server is https now).

## Limits to expect
- Free tiers sleep: warm the ML service before the demo (open /health 1 minute earlier).
- Vercel functions time out (10 s on the free plan by default): the full report with AI may need the ML service to be warm.
