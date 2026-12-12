# BillPilot

**Test tomorrow's billing. Protect today's revenue.**

AI-powered subscription billing simulation and financial regression testing platform *(submitted for Make It Count — Stripe × The Product Folks Bengaluru, Usage-Based Billing track; originally submitted as BillingCrash AI)*.

---

## Live Deployment

- **Frontend (Firebase Hosting)**: https://billpilot-ai.web.app
- **Backend API (Render Free)**: https://billpilot-api-e478.onrender.com
- **API Health Check**: https://billpilot-api-e478.onrender.com/api/v1/health
- **GitHub Repository**: https://github.com/pruthvi-IT/billpilot

---

## Overview & Problem Statement

Subscription pricing changes—new free trials, introductory discounts, and renewal rules—are a high-risk source of silent revenue leaks and customer overbilling. Unit tests that mock Stripe miss configuration mismatches, while manual Stripe Test Clock testing is slow and error-prone.

**BillPilot** lets global SaaS, fintech, and release/QA teams (targeting US, UK, and EU software businesses):
1. Submit an **intended natural-language billing policy** independently from a **proposed Stripe configuration**.
2. Use **Gemini (`gemini-3.1-flash-lite`)** to extract structured rules, detect ambiguities, and generate lifecycle scenarios.
3. Enqueue an asynchronous simulation (`HTTP 202 Accepted`) onto the durable PostgreSQL `execution_jobs` queue (`SELECT FOR UPDATE SKIP LOCKED`), processed by the FastAPI `lifespan` background worker against **Stripe Test Clocks** with stage checkpoints and lease recovery, while Flutter polls every 3s.
4. Verify actual Stripe invoices using a **100% deterministic minor-unit Python engine** (AI never decides `PASS` or `FAIL`).
5. Review evidence-grounded **AI root cause analysis** and prepare a corrected draft in one click.

## Technology Stack & Monetization

- **Frontend**: Flutter Web (`3.41.6`), Material 3, Clean Architecture, `flutter_bloc`/Cubit, `Dio`, `GoRouter`, `GetIt` (Firebase Hosting)
- **Backend**: Python, FastAPI, Pydantic v2, SQLAlchemy 2.x, Psycopg 3, Alembic (Render Free Web Service)
- **Database & Migrations**: Supabase PostgreSQL (`alembic` head `5d8e2f1a9b3c`)
- **CI/CD**: GitHub Actions (`.github/workflows/ci.yml`) running `backend-ci` (Python 3.12 + PostgreSQL 16 + `pytest -v`, 107 tests when `TEST_DATABASE_URL` is set) and `frontend-ci` (Flutter `3.41.6` analyze, 55 tests, and production web build)
- **AI**: Google GenAI SDK (`gemini-3.1-flash-lite`)
- **Payments & Simulation**: Stripe Test Clocks, Customers, Products, Prices, Subscriptions, Coupons, Invoices, Billing Meters (`billingcrash_completed_test_suites`), Hosted Invoice Pages, and verified Webhooks
- **Proposed Monetization**: **$2.00 USD per eligible completed financial test suite** (proposed business model, not validated market demand)

## Hackathon Docs & Security

- [PITCH.md](docs/PITCH.md) — 15s / 30s / 3m / 5m hackathon pitches
- [DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md) — Live demonstration script & fallback strategies
- [ARCHITECTURE.md](ARCHITECTURE.md) — Full system & Mermaid sequence diagrams
- [HACKATHON_SUBMISSION.md](HACKATHON_SUBMISSION.md) — Copy-ready submission & verified CloudDesk evidence
- [JUDGE_QA.md](docs/JUDGE_QA.md) — 32 technical & business Q&A answers
- [FINAL_CHECKLIST.md](docs/FINAL_CHECKLIST.md) — Pre-demo & submission readiness checklist
- [DEPLOYMENT.md](DEPLOYMENT.md) — Render, Supabase, Firebase Hosting, CI/CD, & Stripe webhook guide
- **Security**: All Stripe/Gemini/DB secrets live strictly on the backend; business endpoints require HS256 JWTs with Argon2 password hashing, rate limits, execution caps, strict CORS, and Stripe webhook signature verification.
- **Known Limitations**: MVP supports USD, monthly billing, quantity 1, tax disabled, free trials, and first-paid-month percentage discounts in an isolated Stripe sandbox; single demo workspace account; Render Free tier suspends after 15 minutes of inactivity (30–50s cold start, interrupted worker jobs recover via 120s lease expiration on wake-up).

## Project Structure

```text
billpilot/
├── backend/                  # FastAPI Python backend (BillPilot API)
├── lib/                      # Flutter Web frontend (Clean Architecture + BLoC/Cubit + Dio)
├── web/                      # Flutter Web entrypoint & assets
├── test/                     # Flutter unit & widget tests
├── pubspec.yaml
├── analysis_options.yaml
├── .gitignore
└── README.md
```

---

## Backend Setup (`backend/`)

### Prerequisites

- Python 3.12+ (verified on Python 3.14.0)

### Installation

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

### Configuration

Copy `backend/.env.example` to `backend/.env` and configure Supabase PostgreSQL, Gemini, Stripe sandbox, and demo authentication secrets privately:

```powershell
Copy-Item backend\.env.example backend\.env
.\.venv\Scripts\python.exe -m app.core.security
```

### Run Backend Locally

```powershell
cd backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload
```

- Health check: `http://localhost:8000/api/v1/health`
- Readiness check: `http://localhost:8000/api/v1/ready`
- Swagger UI: `http://localhost:8000/docs`

### Run Backend Tests

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest -v
```

---

## Flutter Web Frontend Setup (`lib/`)

### Prerequisites

- Flutter `3.41.6` (stable)
- Dart `3.11.4`
- Chrome (for local Web development)

### Frontend Architecture

Feature-first Clean Architecture:
- `lib/app/` — App widget, bootstrap (`usePathUrlStrategy`), and `GoRouter` route guards
- `lib/core/` — `AppConfig` (`--dart-define`), `DioClient`, `AuthInterceptor`, `ErrorMapper`, `GetIt` DI, Material 3 `AppTheme`, and responsive breakpoints
- `lib/shared/` — Reusable design-system widgets (`AppPrimaryButton`, `ContentCard`, `StatusBadge`, etc.) and responsive `AppShell` (`AppSidebar` + `AppHeader`)
- `lib/features/` — Feature modules (`auth`, `dashboard`, `projects`, `simulations`, `reports`, `billing`)

### Install Dependencies

```powershell
flutter pub get
```

### Run Frontend Locally

Ensure the FastAPI backend is running on port `8000` with `CORS_ALLOWED_ORIGINS=["http://localhost:3000"]`, then start Flutter Web on port `3000`:

```powershell
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

### Authentication Workflow & Limitations

- Signs in via `POST /api/v1/auth/login` and fetches profile via `GET /api/v1/auth/me`.
- For MVP security, the JWT access token is stored in tab-scoped `window.sessionStorage` (`AuthSessionManager`) so page refreshes preserve the active session while closing the tab or logging out clears it.
- Path-based URLs (`usePathUrlStrategy`) are enabled; when deploying to Firebase Hosting, configure `firebase.json` with a SPA rewrite (`"source": "**", "destination": "/index.html"`).

### Frontend Testing & Build

```powershell
dart format lib test
flutter analyze
flutter test
flutter build web
```

---

## Deployed Environments

- **Frontend (Firebase Hosting)**: https://billpilot-ai.web.app
- **Backend API (Render Free)**: https://billpilot-api-e478.onrender.com
- **API Health Check**: https://billpilot-api-e478.onrender.com/api/v1/health
- **GitHub Repository**: https://github.com/pruthvi-IT/billpilot

See [DEPLOYMENT.md](DEPLOYMENT.md) for full Render, Supabase, Firebase Hosting, and Stripe Sandbox webhook instructions.
