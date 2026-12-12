# BillPilot — System Architecture

## 1. Component Overview
- **Frontend (`lib/`, Firebase Hosting)**: Flutter Web (`3.41.6`), Material 3, Clean Architecture, `flutter_bloc`/Cubit, `Dio`, `GoRouter`, `GetIt`, Light & Obsidian-Slate Dark themes, `sessionStorage` JWT persistence.
- **Backend (`backend/app/`, Render Free Web Service)**: FastAPI, Pydantic v2, SQLAlchemy 2.x, Psycopg 3, Alembic (`5d8e2f1a9b3c`).
- **Database (Supabase PostgreSQL)**: Stores projects, test suites, scenarios, executions, durable `execution_jobs`, deterministic `test_results`, `billing_analyses`, `usage_events`, `billing_invoices`, and `webhook_events`.
- **Async Execution Queue & Worker**: PostgreSQL-backed `execution_jobs` table claimed atomically with `SELECT ... FOR UPDATE SKIP LOCKED` by a FastAPI `lifespan` `ExecutionWorker` running simulations in `asyncio.to_thread` with heartbeats, leases, and Stripe checkpoint recovery.
- **AI Engine**: Google GenAI SDK (`gemini-3.1-flash-lite`) with Pydantic-validated structured JSON outputs (never computes authoritative `PASS`/`FAIL` verdicts).
- **Stripe Sandbox**:
  - **Simulations**: Isolated Test Clocks, Customers, Products, Prices, Coupons, Subscriptions, and Invoices.
  - **Monetization**: Stripe Billing Meters (`billingcrash_completed_test_suites`), Hosted Invoice Pages, and signature-verified webhooks (`POST /api/v1/billing/webhooks/stripe`).
- **CI/CD**: GitHub Actions (`.github/workflows/ci.yml`) running `backend-ci` (Python 3.12 + PostgreSQL 16) and `frontend-ci` (Flutter `3.41.6`).

---

## 2. System Architecture Diagram

```mermaid
flowchart LR
    User["SaaS Engineer (Browser)"] -->|"HTTPS / SPA"| FH["Firebase Hosting (Flutter Web)"]
    FH -->|"REST + Bearer JWT"| API["Render Free (FastAPI)"]
    API -->|"SQLAlchemy / Psycopg 3"| DB["Supabase PostgreSQL"]
    API -->|"Lifespan Worker (SKIP LOCKED)"| Worker["ExecutionWorker"]
    Worker -->|"Test Clocks, Subs, Invoices"| StripeSim["Stripe Sandbox (Simulations)"]
    Worker -->|"Billing Meter Events"| StripeBill["Stripe Sandbox (Monetization)"]
    API -->|"Structured JSON"| Gemini["Gemini API (3.1 Flash Lite)"]
    StripeBill -->|"HMAC Webhooks"| API
    GH["GitHub Actions CI"] -->|"pytest + PG16 / flutter build"| API
```

---

## 3. Asynchronous Execution & Verification Sequence

```mermaid
sequenceDiagram
    participant UI as Flutter Web
    participant API as FastAPI
    participant DB as Supabase PostgreSQL
    participant W as ExecutionWorker
    participant S as Stripe Sandbox

    UI->>API: POST /test-suites/{id}/executions (Idempotency-Key)
    API->>DB: Insert TestExecution(queued) + ExecutionJob(queued)
    API-->>UI: 202 Accepted (execution_id)

    loop Poll every 3s
        UI->>API: GET /executions/{id}
        API-->>UI: status=queued/running, current_stage
    end

    W->>DB: SELECT ... FOR UPDATE SKIP LOCKED (claim job + set lease)
    W->>S: Create Test Clock, Customer, Product, Price, Subscription
    W->>DB: Save Stripe checkpoint & renew heartbeat
    W->>S: Advance Test Clock to first paid & actual period_end renewal
    S-->>W: Finalized Stripe Invoices
    W->>W: Deterministic Minor-Unit Engine (PASS / FAIL)
    W->>DB: Persist TestResult & TestExecution(completed)
    W->>S: Report 1 unit ($2.00) to Stripe Billing Meter
    UI->>API: GET /executions/{id} -> completed (auto-navigate to Report)
```
