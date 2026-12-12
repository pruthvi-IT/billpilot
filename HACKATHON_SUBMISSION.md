# BillPilot — Hackathon Submission

- **Product Name**: BillPilot *(originally submitted as BillingCrash AI)*
- **Tagline**: Test tomorrow's billing. Protect today's revenue.
- **Short Description**: AI-powered subscription billing simulation and deterministic financial regression testing before pricing changes reach production.
- **Hackathon**: Make It Count — Stripe × The Product Folks (Bengaluru)
- **Track**: Usage-Based Billing
- **Live Frontend (Firebase Hosting)**: https://billpilot-ai.web.app
- **Live Backend API (Render Free)**: https://billpilot-api-e478.onrender.com
- **GitHub Repository**: https://github.com/pruthvi-IT/billpilot

---

## 1. Problem Statement
Subscription pricing changes—new free trials, introductory promotional discounts, and renewal rules—are a high-risk source of silent revenue leaks and customer overbilling. Traditional unit tests mock Stripe and miss real Stripe billing configuration mismatches, while testing billing lifecycles manually with Stripe Test Clocks requires engineers to hand-craft scenarios, advance clocks across cycles, and inspect invoices by hand.

## 2. Proposed Solution
**BillPilot** is an AI-powered subscription billing simulation and financial regression testing platform. Teams enter their intended natural-language billing policy independently from their proposed Stripe configuration. BillPilot uses **Gemini** to extract structured rules, detect ambiguities, and generate lifecycle scenarios, enqueues an asynchronous simulation onto a **PostgreSQL-backed durable job queue** against **Stripe Test Clocks**, evaluates actual Stripe invoices using a **100% deterministic minor-unit Python engine**, and uses Gemini again to explain discrepancies and prepare a corrected draft configuration.

## 3. Target Audience
- **Primary Segments**: Global SaaS, subscription software, fintech, release/QA, and billing platform engineering teams (especially in the **United States, United Kingdom, and Europe**) shipping new pricing plans or promotional offers.
- **Demonstration Persona**: *CloudDesk Engineering* (fictional SaaS team used for end-to-end sandbox demonstration).

## 4. AI Use Case (Beyond a Chatbot)
Gemini (`gemini-3.1-flash-lite` via `google-genai` structured outputs) performs three concrete backend workflows:
1. **Policy Extraction & Ambiguity Detection**: Converts natural-language billing requirements into structured pricing rules (`currency`, `recurring_price_minor`, `trial_days`, `first_paid_month_discount_percent`, `renewal_price_minor`, `tax_enabled`, `quantity`) and surfaces missing or unsupported requirements.
2. **Scenario Generation**: Produces ordered lifecycle scenarios (`free_trial`, `first_paid_invoice`, `subscription_renewal`) while deterministic Python calculates authoritative expected minor-unit amounts.
3. **Evidence-Grounded Root Cause Analysis**: Explains verified `FAIL` discrepancies using persisted Stripe invoice evidence and recommends typed configuration changes without ever altering `PASS`/`FAIL` verdicts.

## 5. Stripe Use Case
- **Stripe Test Clocks, Customers, Products, Prices, Subscriptions, Coupons, & Invoices**: Simulates multi-cycle subscription lifecycles asynchronously in an isolated Stripe sandbox and retrieves finalized invoice evidence using actual subscription billing periods.
- **Stripe Billing Meters (`billingcrash_completed_test_suites`)**: Reports 1 billable usage unit (`$2.00 USD`) per eligible completed test suite execution (idempotently keyed by `execution_id`), regardless of whether financial assertions pass or fail.
- **Stripe Hosted Invoice Pages & Webhooks**: Syncs metered invoices for the configured paying customer, opens validated `invoice.stripe.com` payment links, and verifies webhook signatures (`POST /api/v1/billing/webhooks/stripe`) idempotently with monotonic out-of-order reconciliation.

## 6. Usage-Based Monetization
- **Proposed Pricing**: **$2.00 USD per eligible completed financial test suite** (proposed hackathon business model; not validated market demand).
- Incomplete, cancelled, queued, or infrastructure-failed executions, policy analysis, scenario generation, AI root cause analysis, and report viewing are never billed.

## 7. Technical Architecture
- **Frontend**: Flutter Web (`3.41.6`, Material 3, Clean Architecture, `flutter_bloc`/Cubit, `Dio`, `GoRouter`, `GetIt`, Light & Obsidian-Slate Dark themes) on Firebase Hosting.
- **Backend**: FastAPI + Pydantic v2 + SQLAlchemy 2.x + Alembic (`5d8e2f1a9b3c`) + `SELECT FOR UPDATE SKIP LOCKED` PostgreSQL job queue (`execution_jobs`) and FastAPI `lifespan` worker on Render Free Web Service.
- **Database**: Supabase PostgreSQL (Session Pooler).
- **CI/CD**: GitHub Actions (`.github/workflows/ci.yml`) running `backend-ci` (Python 3.12 + PostgreSQL 16 + 107 tests) and `frontend-ci` (Flutter analyze, 55 tests, and production web build).
- **Security**: Argon2 password hashing, short-lived HS256 JWTs, per-endpoint rate limits, DB-backed active-execution concurrency protection, strict CORS, and backend-only AI/Stripe secrets.

## 8. Product Differentiation
Traditional Stripe testing requires engineers to manually write scenarios, advance Test Clocks, and calculate expected invoice totals. BillPilot separates business pricing intent from proposed Stripe configuration, generates reviewable test scenarios from natural language, and verifies real Stripe Test Clock invoices deterministically in integer minor units.

## 9. Verified Live Demonstration Evidence
- **Demo Project / Suite**: `clouddesk saas` / `CloudDesk Subscription Lifecycle`
- **Latest Async Worker Execution ID**: `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` (`completed`)
  - **Stripe Resources**: `clock_1UltBXSjJxFChmJpCTFWd36M`, `cus_VnU9HLKuRDiaCQ`, `sub_1UltBbSjJxFChmJpiJxHVuOG`
  - **Free trial** (`in_1UltBcSjJxFChmJp0dqBVYBC`): Expected `$0.00` vs Actual `$0.00` (`PASS`)
  - **First paid invoice** (`in_1UltBoSjJxFChmJpdfKy2wEU`): Expected `$23.20` vs Actual `$29.00` — **Difference `+$5.80` (`FAIL`, overbilling)**
  - **Subscription renewal** (`in_1UltCTSjJxFChmJp8a6yqLX6`): Expected `$29.00` vs Actual `$29.00` (`PASS`)
  - **Hypothetical Exposure across 1,000 customers**: `$5,800` (hypothetical illustration)
- **Usage & Payment Evidence**:
  - Usage event: `status: reported`, `quantity: 1`, `unit_price_minor: 200` (`$2.00 USD`)
  - Paid metered invoice: `in_1UlnCUSjJxFChmJp6KGmSLsD` (`$8.00 USD`, `status: paid`, verified via webhook)

## 10. Demo Video Description (Copy-Ready)
> BillPilot tests tomorrow's subscription billing changes before they reach production customers. In this demo, CloudDesk Engineering promises a 14-day free trial, $29/month, and 20% off the first paid month—but their proposed Stripe configuration accidentally disables the introductory discount. BillPilot uses Gemini to extract rules and generate lifecycle scenarios, runs an asynchronous Stripe Test Clock simulation via a PostgreSQL job queue, deterministically flags the exact +$5.80 first-paid-month overbilling discrepancy on real Stripe invoice evidence, explains the root cause with AI, prepares a corrected configuration, and meters $2.00 per completed test suite via Stripe Billing Meters and Hosted Invoice Payments.

## 11. Future Roadmap
- Proration, plan upgrades/downgrades, annual billing intervals, Stripe Tax support, multi-seat tiers, and automated GitHub PR billing regression checks.
