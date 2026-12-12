# BillPilot — Live Demonstration Script & Fallback Guide

**Live URL**: https://billpilot-ai.web.app  
**Demo Account**: `engineering@clouddesk.dev` *(provide password privately via submission form)*

---

## Presenter Navigation Flow (3-Minute Demo)

1. **Pre-Demo Warm-Up (30s before presenting)**
   - Open https://billpilot-ai.web.app in Chrome so the Render Free backend wakes from cold start.
   - Sign in as **CloudDesk Engineering** (`engineering@clouddesk.dev`).

2. **Overview Dashboard (0:00–0:30)**
   - Show the **Overview** cards: Total Projects, Completed Test Suites, Failed Financial Checks, and **Sandbox Overbilling (`$5.80`)**.
   - Point out the **Sandbox Environment** badge and optional Sun/Moon Obsidian-Slate dark mode toggle in the header.

3. **Policy Intent vs. Proposed Stripe Configuration (0:30–1:15)**
   - Click **Simulations** in the left sidebar → open **CloudDesk Subscription Lifecycle** (or click **New Simulation** → **Load Example**).
   - Point out the two independent inputs:
     - **Natural-Language Billing Policy**: *"Customers receive a 14-day free trial. The monthly subscription costs $29. The first paid month receives a 20% discount. All subsequent renewals cost $29. No taxes apply."*
     - **Proposed Stripe Configuration**: `$29/month`, `14-day trial`, **Introductory Discount = Disabled**.
   - Show Gemini's **AI-Extracted Rules** and the **3 generated scenarios** (`$0.00`, `$23.20`, `$29.00`).

4. **Asynchronous Execution & Deterministic Financial Report (1:15–2:15)**
   - Open **Reports** → click **View Report** on completed execution `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` *(or click **Run Simulation** if running live: returns `HTTP 202 Accepted` immediately, polls `queued → running → completed` every 3s, and auto-navigates to the report)*.
   - Show the **Discrepancy Hero Banner** and deterministic minor-unit table:
     - **Free trial** (`in_1UltBcSjJxFChmJp0dqBVYBC`): Expected `$0.00` vs Actual `$0.00` → **PASS**
     - **First paid invoice** (`in_1UltBoSjJxFChmJpdfKy2wEU`): Expected `$23.20` vs Actual `$29.00` → **`+$5.80` Overbilling (FAIL)**
     - **Subscription renewal** (`in_1UltCTSjJxFChmJp8a6yqLX6`): Expected `$29.00` vs Actual `$29.00` → **PASS**
   - Click **Inspect** on the failed row to display the persisted Stripe invoice evidence.
   - Highlight the **Hypothetical Financial Impact**: `$5.80 × 1,000 customers = $5,800` hypothetical exposure.
   - Scroll to **AI Root Cause Analysis** and click **Prepare Corrected Test Suite** to show the one-click draft enabling the 20% first-month discount.

5. **Usage-Based Billing & Stripe Payment (2:15–3:00)**
   - Click **Usage & Billing** in the sidebar.
   - Show **Usage-Based Billing (`$2.00` per completed test suite)**, **Stripe Billing Meter (`billingcrash_completed_test_suites`)**, **Usage History** (`reported`, `$2.00`), **Upcoming Invoice Estimate**, and **Stripe Invoice History** showing webhook-verified paid invoice `in_1UlnCUSjJxFChmJp6KGmSLsD` (`$8.00 USD`, `PAID`).

---

## Extended 5-Minute Demo Additions
- Open **Projects → clouddesk saas** and **Execution History** to show isolated historical runs.
- Explain **Clarification Workflow**: incomplete policies move to `needs_clarification` rather than guessing prices.
- Open **Invoice Details** (`/billing/invoices/in_1UlnCUSjJxFChmJp6KGmSLsD`) to show webhook-verified `paid_at` timestamp.

---

## Demo Fallback Strategies

| Scenario | Fallback Action |
| :--- | :--- |
| **Render Cold Start (30–50s)** | Explain Render Free tier wake-up; pre-warm 30s before presenting or retry once awake. |
| **Slow Internet** | Keep execution `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` open in a second tab as a clearly labeled previously completed run. |
| **Stripe Test Clock Delay** | Trigger **Run Simulation** to show live `queued`/`running` progress (`clock_...`), then switch to historical execution `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` (stating transparently it is a previously completed run). |
| **Gemini Quota Exhaustion** | Deterministic verification & financial reports operate independently of Gemini; show the persisted AI analysis on `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc`. |
| **Backend Temporary Unavailability** | Use the **Offline Backup** screenshots/exports and explain the `HTTP 202` + PostgreSQL `execution_jobs` architecture. |
| **Authentication Expiration** | JWTs last 60 minutes in `sessionStorage`; if expired (`401`), sign back in with `engineering@clouddesk.dev` (takes 3 seconds). |
| **Delayed Stripe Meter Events** | Show the local `UsageEvent` (`reported` with stable `billpilot_exec_{id}`) and explain Stripe's asynchronous meter aggregation window. |
| **Delayed Invoice Webhooks** | Point out that `GET /api/v1/billing/invoices?sync=true` safely reconciles authoritative Stripe invoice state alongside webhooks. |
