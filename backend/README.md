# CarCheck PK Backend (Phase 1, 3, 4)

Run locally:
1. `npm install`
2. copy `.env.example` to `.env`, fill MONGODB_URI, JWT_SECRET, ML_SERVICE_URL (and the AI keys, optional)
3. start the ML service (ml-service/README.md) on port 8000
4. `npm run dev`
5. `npm test`  (86 tests: rules, agent, guards, AI adapters with fake servers; no DB, no internet needed)

Optional data loading:
    node scripts/import-listings.js ../ml-service/data/clean/listings.csv --reset   # similar listings
    node scripts/seed-knowledge.js src/data/knowledge-template.json                 # model-specific checklist notes (verified facts only)

## AI on/off
- `LLM_PROVIDER` empty: no AI. Reports still get price, flags, verdict, checklist, template messages.
- `LLM_PROVIDER=groq` or `gemini`, plus `LLM_MODEL` and the matching key: the agent chooses tools, the AI writes the summary and seller messages, parses pasted listings and answers chat.
- If the AI is configured but down: error AI_UNAVAILABLE, quota refunded (NFR-30).

## Endpoints (/api/v1, JSON, protected ones need `Authorization: Bearer <token>`)
- GET  /health
- POST /auth/register, POST /auth/login, GET /auth/me, DELETE /auth/account
- POST /listings/parse {text}                  -> {fields, missing}  (AI; no quota used; links are not opened)
- POST /reports {make, model, year, mileage, price, city?, fuel?, transmission?, engineCc?}
- GET  /reports, GET /reports/:id, DELETE /reports/:id
- GET  /reports/:id/trace
- GET  /reports/:id/chat, POST /reports/:id/chat {message}
- POST /reports/:id/feedback {correct, note?}
- PATCH /reports/:id/checklist {index, done}

Error codes: QUOTA_EXCEEDED 403, AI_UNAVAILABLE / AI_NOT_CONFIGURED / ML_UNAVAILABLE / ML_NOT_CONFIGURED 503,
LINK_NOT_FETCHED 400, PARSE_FAILED 422, REPORT_NOT_READY 409, VALIDATION_ERROR 400, UNAUTHORIZED 401, NOT_FOUND 404.

## Adding an agent tool
Create ONE file in src/agent/tools/ exporting {name, description, run(ctx), requires?, required?}. Nothing else changes.
