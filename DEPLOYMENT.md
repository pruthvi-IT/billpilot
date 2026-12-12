# BillPilot Deployment Guide (Free-Tier Stack)

## 1. Architecture Overview
- **Frontend**: Flutter Web hosted on **Firebase Hosting** (Spark plan).
- **Backend**: FastAPI (`backend/app/main.py`) hosted on **Render** (Free Web Service).
- **Database**: **Supabase PostgreSQL** (Free plan) via SQLAlchemy 2.x + Psycopg 3 + Alembic (`5d8e2f1a9b3c`).
- **Execution Engine**: Asynchronous `HTTP 202` enqueue (`POST /api/v1/test-suites/{suite_id}/executions`) backed by a durable PostgreSQL `execution_jobs` queue (`SELECT FOR UPDATE SKIP LOCKED`), FastAPI `lifespan` background worker (`EXECUTION_WORKER_ENABLED=true`), Stripe checkpoint recovery, and 3s Flutter polling.
- **AI**: Google GenAI SDK (`gemini-3.1-flash-lite`) via backend only.
- **Billing & Simulation**: Stripe Sandbox Test Clocks, Billing Meters (`billingcrash_completed_test_suites`), Hosted Invoice Pages, and verified webhooks.

---

## 2. GitHub Repository Setup
1. Initialize Git at the repository root (`billpilot/`) if not already initialized:
   ```bash
   git init
   git branch -M main
   git status
   ```
2. Verify that `backend/.env`, `.venv/`, `build/`, and `.firebase/` do **not** appear in `git status`.
3. Create a new GitHub repository named `billpilot` (separate from any older BillingCrash AI repo), add the remote, and push:
   ```bash
   git add .
   git commit -m "chore: prepare BillPilot for Render and Firebase deployment"
   git remote add origin https://github.com/<your-username>/billpilot.git
   git push -u origin main
   ```

---

## 3. Supabase Database Readiness & Migrations
1. Use the existing Supabase PostgreSQL **Session Pooler** connection string (`postgresql://postgres.<ref>:<password>@aws-0-<region>.pooler.supabase.com:5432/postgres`).
2. Verify migration state from `backend/`:
   ```bash
   alembic current
   alembic heads
   ```
   Expected head: `5d8e2f1a9b3c (head)`.
3. If applying pending migrations against Supabase:
   ```bash
   alembic upgrade head
   ```

---

## 4. Render Free Web Service Setup
1. Open the **Render Dashboard** → **New +** → **Web Service** (or **Blueprint** using `render.yaml`).
2. Connect the `billpilot` GitHub repository (`main` branch).
3. Configure:
   - **Name**: `billpilot-api`
   - **Root Directory**: `backend`
   - **Runtime**: `Python 3` (pinned in `backend/runtime.txt` to `3.12.8`)
   - **Instance Type**: `Free`
   - **Build Command**: `pip install -r requirements.txt`
   - **Start Command**: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
   - **Health Check Path**: `/api/v1/health`

### Required Render Environment Variables
Enter secrets privately in the Render Dashboard (never commit them):
- `APP_ENV=production`
- `DATABASE_URL=<supabase-session-pooler-url>`
- `GEMINI_API_KEY=<private-gemini-key>`
- `GEMINI_MODEL=gemini-3.1-flash-lite`
- `STRIPE_SECRET_KEY=<assigned-stripe-sandbox-sk_test-key>`
- `STRIPE_WEBHOOK_SECRET=<deployed-stripe-webhook-whsec-secret>`
- `STRIPE_BILLING_METER_EVENT_NAME=billingcrash_completed_test_suites`
- `STRIPE_BILLING_METER_ID=<existing-meter-id>`
- `STRIPE_BILLING_PRICE_ID=<existing-price-id>`
- `STRIPE_BILLING_CUSTOMER_ID=<existing-customer-id>`
- `STRIPE_BILLING_SUBSCRIPTION_ID=<existing-subscription-id>`
- `BILLING_UNIT_PRICE_MINOR=200`
- `BILLING_CURRENCY=USD`
- `BILLING_USAGE_REPORTING_ENABLED=true`
- `BILLING_PAYMENT_COLLECTION_ENABLED=true`
- `BILLING_DEMO_INVOICE_FINALIZATION_ENABLED=true`
- `DEMO_ACCOUNT_EMAIL=<demo-email>`
- `DEMO_ACCOUNT_PASSWORD_HASH=<argon2-password-hash>`
- `JWT_SECRET_KEY=<secure-random-secret>`
- `JWT_ALGORITHM=HS256`
- `JWT_ACCESS_TOKEN_EXPIRE_MINUTES=60`
- `CORS_ALLOWED_ORIGINS=["https://<firebase-project-id>.web.app","https://<firebase-project-id>.firebaseapp.com"]`
- `RATE_LIMIT_ENABLED=true`
- `MAX_LOGIN_ATTEMPTS_PER_MINUTE=5`
- `MAX_AI_REQUESTS_PER_MINUTE=5`
- `MAX_EXECUTIONS_PER_HOUR=5`
- `MAX_CONCURRENT_EXECUTIONS=1`
- `MAX_DAILY_EXECUTIONS=20`

---

## 5. Firebase Hosting Deployment
1. Install / verify Firebase CLI (`firebase --version`) and sign in (`firebase login`).
2. Select or initialize your Firebase project in `.firebaserc` (`firebase use <project-id>`).
3. Build the Flutter Web release bundle pointing to the deployed Render URL:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   flutter build web --release --dart-define=API_BASE_URL=https://<actual-render-service>.onrender.com/api/v1 --dart-define=APP_ENV=production
   ```
4. Deploy to Firebase Hosting:
   ```bash
   firebase deploy --only hosting
   ```
5. Update `CORS_ALLOWED_ORIGINS` in Render with the exact `https://<firebase-project-id>.web.app` and `https://<firebase-project-id>.firebaseapp.com` origins and redeploy Render if needed.

---

## 6. Deployed Stripe Webhook Setup
1. Open **Stripe Dashboard (Sandbox)** → **Developers** → **Webhooks** → **Add destination**.
2. Endpoint URL: `https://<actual-render-service>.onrender.com/api/v1/billing/webhooks/stripe`
3. Subscribe to:
   - `invoice.finalized`
   - `invoice.paid`
   - `invoice.payment_succeeded`
   - `invoice.payment_failed`
   - `invoice.updated`
   - `invoice.voided`
   - `invoice.marked_uncollectible`
   *(Any other Stripe events sent to this endpoint are safely acknowledged as `ignored` without modifying invoice data.)*
4. Copy the new `whsec_...` signing secret into `STRIPE_WEBHOOK_SECRET` on Render (do not reuse local Stripe CLI secrets).

---

## 7. Verification Commands
```bash
curl https://<actual-render-service>.onrender.com/api/v1/health
curl https://<actual-render-service>.onrender.com/api/v1/ready
```
Expected health: `{"status":"ok","service":"billpilot-api","version":"0.1.0"}`
Expected ready: `{"status":"ready","database":"connected"}`

---

## 8. Durable Worker & Free-Tier Limitations
- **Render Free Cold Starts & Suspension**: Services sleep after 15 minutes of inactivity and may take 30–50 seconds on the first request. Because the background `ExecutionWorker` runs inside the FastAPI web service lifespan (`EXECUTION_WORKER_ENABLED=true`, polling every `2.0s`), Render free-tier suspension pauses in-memory polling; any interrupted job has a `120s` lease (`EXECUTION_JOB_LEASE_SECONDS=120`, heartbeat every `20.0s`) and is automatically reclaimed and resumed from its persisted Stripe checkpoint once the service wakes up.
- **Retry & Polling Defaults**: Jobs retry transient Stripe/network errors up to `EXECUTION_JOB_MAX_ATTEMPTS=3` with exponential backoff (`EXECUTION_JOB_RETRY_BASE_SECONDS=5.0`). Flutter polls `GET /api/v1/executions/{id}` every `3s` (backing off up to `15s` on transient errors).
- **No Auto-Retry on Mutations**: Payment calls are never auto-retried on timeout; execution creation supports `Idempotency-Key` and PostgreSQL partial unique indexes to prevent duplicate active runs or $2 usage charges.

---

## 9. GitHub Actions CI & Release Rollback Plan
- **Automated CI (`.github/workflows/ci.yml`)**: Runs on every push and pull request to `main`:
  - `backend-ci`: Python 3.12 + PostgreSQL 16 service container, `alembic upgrade head`, and full `pytest -v` including PostgreSQL concurrency tests (`TEST_DATABASE_URL`).
  - `frontend-ci`: Flutter `3.41.6`, `flutter pub get`, `flutter analyze`, `flutter test`, and production `flutter build web --release`.
- **Last Known Stable Production Commit**: `cdce3ff` (deployed to Render and Firebase Hosting `https://billpilot-ai.web.app`).
- **Render Rollback**: Open Render Dashboard → `billpilot-api` → **Events** → **Rollback** to commit `cdce3ff` (or `8894b23`).
- **Firebase Hosting Rollback**: Run `firebase hosting:rollback --project billpilot-ai` (or redeploy a previous release from Firebase Console → Hosting → Release history).
- **Database Migration Compatibility**: Migrations `4c9d1e2f3a4b` and `5d8e2f1a9b3c` are strictly additive and backward-compatible; avoid running `alembic downgrade` against production Supabase unless a schema rollback is explicitly required.
- **Demo Fallback**: Completed demo execution `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` (with persisted Stripe evidence, financial report, and usage record) remains directly accessible in read-only mode if external Stripe/Gemini services experience an outage.
