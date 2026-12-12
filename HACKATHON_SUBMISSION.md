# BillPilot — Hackathon Submission

- **Product Name**: BillPilot *(originally submitted as BillingCrash AI)*
- **Tagline**: Test tomorrow's billing. Protect today's revenue.
- **Hackathon**: Make It Count — Stripe × The Product Folks (Bengaluru)
- **Track**: Usage-Based Billing
- **Live Frontend (Firebase Hosting)**: https://billpilot-ai.web.app
- **Live Backend API (Render Free)**: https://billpilot-api-e478.onrender.com
- **GitHub Repository**: https://github.com/pruthvi-IT/billpilot

---

## 1. Problem Statement
Subscription pricing changes—new free trials, introductory promotional discounts, and renewal rules—are a high-risk source of silent revenue leaks and customer overbilling. Traditional unit tests mock Stripe and miss real Stripe billing configuration mismatches, while testing billing lifecycles manually with Stripe Test Clocks requires engineers to hand-craft scenarios, advance clocks across cycles, and inspect invoices by hand.

## 2. Proposed Solution
**BillPilot** is an AI-powered subscription billing simulation and financial regression testing platform. Teams enter their intended natural-language billing policy independently from their proposed Stripe configuration. BillPilot uses **Gemini** to extract structured rules, detect ambiguities, and generate lifecycle scenarios, then simulates the proposed configuration against **Stripe Test Clocks**, evaluates actual Stripe invoices using a **100% deterministic minor-unit Python engine**, and uses Gemini again to explain discrepancies and prepare a corrected draft configuration.

## 3. Target International Customer
- **Primary Segments**: Global SaaS, subscription software, fintech, and release/QA engineering teams in the **United States, United Kingdom, and Europe** launching or updating subscription pricing and promotions.
- **Demonstration Persona**: *CloudDesk Engineering* (fictional SaaS team used for end-to-end sandbox demonstration).

## 4. AI Use Case (Beyond a Chatbot)
Gemini (`gemini-3.1-flash-lite` via `google-genai` structured outputs) performs three concrete backend workflows:
1. **Policy Extraction & Ambiguity Detection**: Converts natural-language billing requirements into structured pricing rules (`currency`, `recurring_price_minor`, `trial_days`, `first_paid_month_discount_percent`, `renewal_price_minor`, `tax_enabled`, `quantity`) and surfaces missing or unsupported requirements.
2. **Scenario Generation**: Produces ordered lifecycle scenarios (`free_trial`, `first_paid_invoice`, `subscription_renewal`) while deterministic Python calculates authoritative expected minor-unit amounts.
3. **Evidence-Grounded Root Cause Analysis**: Explains verified `FAIL` discrepancies using persisted Stripe invoice evidence and recommends typed configuration changes without ever altering `PASS`/`FAIL` verdicts.

## 5. Stripe Use Case
- **Stripe Test Clocks, Customers, Products, Prices, Subscriptions, Coupons, & Invoices**: Simulates multi-cycle subscription lifecycles in an isolated Stripe sandbox and retrieves finalized invoice evidence.
- **Stripe Billing Meters (`billingcrash_completed_test_suites`)**: Reports 1 billable usage unit (`$2.00 USD`) per eligible completed test suite execution (idempotently keyed by `execution_id`), regardless of whether financial assertions pass or fail.
- **Stripe Hosted Invoice Pages & Webhooks**: Syncs metered invoices, opens validated `invoice.stripe.com` payment links, and verifies webhook signatures (`POST /api/v1/billing/webhooks/stripe`) idempotently in PostgreSQL.

## 6. Monetization Model
- **Proposed Pricing**: **$2.00 USD per eligible completed financial test suite** (proposed hackathon business model; not validated market demand).
- Incomplete, cancelled, or infrastructure-failed executions, policy analysis, scenario generation, AI root cause analysis, and report viewing are not billed.

## 7. Differentiation
Traditional Stripe testing requires engineers to manually write scenarios and calculate expected invoice totals. BillPilot separates business pricing intent from proposed Stripe configuration, generates reviewable test scenarios from natural language, and verifies real Stripe Test Clock invoices deterministically in integer minor units.

## 8. Technical Architecture
- **Frontend**: Flutter Web (Material 3, Clean Architecture, `flutter_bloc`/Cubit, `Dio`, `GoRouter`, `GetIt`) on Firebase Hosting.
- **Backend**: FastAPI + Pydantic v2 + SQLAlchemy 2.x + Alembic on Render Free Web Service.
- **Database**: Supabase PostgreSQL (Session Pooler).
- **Security**: Argon2 password hashing, short-lived HS256 JWTs, per-endpoint rate limits, execution concurrency/daily caps, strict CORS, and backend-only AI/Stripe secrets.

## 9. Verified Live Demonstration Evidence
- **Demo Execution ID**: `9231671a-23e6-4a46-860a-9e15fa030624` (`completed`)
  - **Free trial** (`in_1UlpoTSjJxFChmJpK2VRra7T`): Expected `$0.00` vs Actual `$0.00` (`PASS`)
  - **First paid invoice** (`in_1UlpoaSjJxFChmJpbWwNbGRm`): Expected `$23.20` vs Actual `$29.00` — **Difference `+$5.80` (`FAIL`, overbilling)**
  - **Subscription renewal** (`in_1UlppHSjJxFChmJpGiiKNvew`): Expected `$29.00` vs Actual `$29.00` (`PASS`)
- **Usage & Payment Evidence**:
  - Reported meter usage events: `2` (`status: reported`, `quantity: 1`, `unit_price_minor: 200`)
  - Paid metered invoice: `in_1UlnCUSjJxFChmJp6KGmSLsD` (`$8.00 USD`, `status: paid`, verified via webhook)

## 10. Known Limitations & Future Roadmap
- **MVP Scope**: Supports USD, monthly intervals, quantity 1, tax disabled, free trials, and first-paid-month percentage discounts in an isolated Stripe sandbox (does not test arbitrary customer application code or proration/multi-seat tiers yet).
- **Render Free Tier**: Cold starts after 15 minutes of inactivity can take 30–50 seconds.
- **Roadmap**: Proration, upgrades/downgrades, annual plans, Stripe Tax, multi-seat tiers, and CI/CD GitHub Actions integration.
