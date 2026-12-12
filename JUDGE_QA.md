# BillPilot — Judge Q&A (32 Questions)

## Problem Validation & Differentiation
1. **What problem does BillPilot solve?**
   It catches subscription billing configuration discrepancies (missing promotional discounts, wrong trial durations, or incorrect renewal prices) in an isolated Stripe sandbox before they reach production customers.
2. **How painful is this problem in real SaaS teams?**
   Product and finance teams write pricing rules in plain English while engineers configure Stripe manually. A single missed introductory discount across 1,000 customers ($5.80/customer = $5,800) causes refunds, support tickets, and churn.
3. **Why not use Stripe Test Clocks directly?**
   Stripe Test Clocks provide the time-advancement primitive, but engineers still have to script customers, prices, coupons, and subscriptions, advance clocks per cycle, parse invoices, and compare totals by hand. BillPilot automates the entire workflow from business policy to evidence-backed report.
4. **How is BillPilot different from unit tests or manual QA?**
   Unit tests mock Stripe and miss real Stripe configuration behavior. Manual QA is slow and mixes intended policy with current Stripe settings. BillPilot keeps business intent independent from proposed Stripe config and verifies real Stripe invoices.
5. **Who are your competitors, and how do you differ?**
   Teams today rely on ad-hoc QA scripts, manual Stripe Dashboard checks, or general API test runners. BillPilot is purpose-built for subscription pricing intent → Stripe Test Clock simulation → deterministic minor-unit financial assertions.

## Target Customers & Go-To-Market
6. **Who is the target customer?**
   Global SaaS, subscription software, fintech, release/QA, and billing platform engineering teams (especially in the US, UK, and Europe) shipping new pricing plans or promotional offers.
7. **How would you acquire international customers?**
   Developer-first distribution via Stripe App Marketplace, engineering communities, technical guides on Stripe billing regression testing, and self-serve sandbox onboarding for US/UK/EU SaaS teams.

## Business Model & Pricing
8. **How does BillPilot make money?**
   Usage-based billing: **$2.00 USD per eligible completed financial test suite** via Stripe Billing Meters (`billingcrash_completed_test_suites`).
9. **Is the $2 pricing validated by market demand?**
   No—$2 per completed test suite is a proposed hackathon business model for demonstration, not validated market demand.
10. **Why charge on failed financial suites too?**
    Catching a billing bug before launch is the core value BillPilot delivers. Infrastructure failures, cancelled/queued runs, AI policy analysis, scenario generation, and report viewing are never billed.

## Stripe Integration
11. **How does BillPilot use Stripe?**
    It uses Stripe Test Clocks, Customers, Products, Prices, Coupons, Subscriptions, and Invoices for isolated simulations, plus Stripe Billing Meters, Hosted Invoice Pages, and verified Webhooks for BillPilot's own usage monetization.
12. **How do you prevent simulation resources from polluting paying customer billing?**
    Simulations create temporary test-clock customers (`cus_...`), while monetization bills a separate configured paying customer (`STRIPE_BILLING_CUSTOMER_ID` / `STRIPE_BILLING_SUBSCRIPTION_ID`). Invoice sync, listing, and webhooks reject any invoice outside the paying account.
13. **Does BillPilot support Stripe's newer API invoice shapes?**
    Yes—our invoice parser extracts subscription IDs from both legacy `invoice.subscription` and newer `invoice.parent.subscription_details.subscription` (and line-item parents) used in Stripe SDK 17.x / 2025+ APIs.

## Gemini Integration & Hallucination Prevention
14. **Why is Gemini necessary instead of simple regex/forms?**
    Product and finance teams write pricing policies in unstructured natural language. Gemini converts messy requirements into structured rules, flags missing or contradictory clauses (`needs_clarification`), drafts scenarios, and explains verified discrepancies.
15. **What prevents AI hallucinations from affecting financial results?**
    Gemini never computes authoritative expected amounts and never decides `PASS` or `FAIL`. Deterministic Python calculates expected minor-unit amounts and compares actual Stripe invoices independently.
16. **How do you ground AI root cause analysis?**
    `root_cause_analysis_service.py` sends only sanitized execution/invoice evidence (no secrets/PII) and rejects any Gemini finding that cites fabricated invoice IDs or invalid configuration fields.
17. **What happens if Gemini is unavailable or hits quota?**
    Deterministic financial verification and persisted financial reports remain 100% accessible independently of Gemini.

## Financial Accuracy
18. **How does BillPilot avoid floating-point rounding bugs?**
    All monetary values are stored as PostgreSQL `BigInteger` and compared in pure Python integer minor units (`actual_amount_minor - expected_amount_minor`).
19. **How do you handle monthly renewal dates across 28/30/31-day months?**
    `stripe_simulation_service.py` retrieves the actual Stripe subscription's `current_period_end` before advancing the Test Clock to renewal rather than relying on a fixed 30- or 32-day assumption.
20. **Can missing Stripe invoice evidence produce a false PASS?**
    Never—missing, draft, void, currency-mismatched, livemode, or ambiguous multi-invoice evidence returns `error` (`inconclusive`), never `pass` or `fail`.

## Usage Billing & Webhook Idempotency
21. **How do you prevent duplicate $2 usage charges?**
    `usage_events` enforces database unique constraints on `execution_id` and `stripe_event_identifier` (`billpilot_exec_{id}`), handles concurrent `IntegrityError` conflicts cleanly, and passes stable Stripe idempotency keys.
22. **How do you handle out-of-order Stripe webhooks?**
    `billing_payment_service.py` uses monotonic status ranks (`draft < open < void/uncollectible < paid`), `last_stripe_event_created_at`, and `SELECT ... FOR UPDATE` row locking so a delayed `invoice.finalized` cannot regress a `paid` invoice back to `open`.
23. **How do you prevent duplicate webhook processing under concurrency?**
    `webhook_events` enforces a unique constraint on `stripe_event_id`; concurrent `IntegrityError` conflicts roll back and return HTTP `200` (`duplicate=True`), while transient DB errors roll back atomically so Stripe can retry.

## PostgreSQL Job Queue & Worker Recovery
24. **Why use a PostgreSQL job queue instead of Redis/Celery?**
    A durable `execution_jobs` table in Supabase PostgreSQL with `SELECT ... FOR UPDATE SKIP LOCKED` eliminates extra infrastructure and cost while guaranteeing atomic job claiming across workers.
25. **How do you prevent HTTP timeouts during 60–180s Stripe Test Clock simulations?**
    `POST /api/v1/test-suites/{suite_id}/executions` persists `TestExecution` + `ExecutionJob` atomically and returns `HTTP 202 Accepted` immediately. A FastAPI `lifespan` `ExecutionWorker` runs simulations in `asyncio.to_thread`, while Flutter polls every 3s.
26. **What happens if the server restarts mid-simulation?**
    Each job has a `120s` lease renewed via `20s` heartbeats, and each Stripe stage persists checkpoints (`clock_id`, `customer_id`, `subscription_id`, collected invoices). After restart, expired-lease jobs are reclaimed and resumed safely from checkpoints without creating duplicate Stripe resources.

## Security
27. **How do you protect API keys and customer credentials?**
    Stripe secret keys, webhook secrets, Gemini keys, and DB URLs live strictly on the FastAPI backend (verified absent from `build/web/main.dart.js`). Business endpoints require Argon2-backed HS256 JWTs, strict CORS, and rate limits.
28. **Do you ever collect raw credit card details?**
    No—all payments redirect to Stripe-hosted `invoice.stripe.com` pages, and payment confirmation is updated only via HMAC-verified Stripe webhooks.

## Scalability, Limitations & Roadmap
29. **How would BillPilot scale beyond the hackathon MVP?**
    By extracting `ExecutionWorker` into dedicated horizontal worker containers polling the same PostgreSQL `SKIP LOCKED` queue, alongside read replicas and multi-tenant organization isolation.
30. **Can BillPilot test production application code?**
    No—in the MVP, BillPilot validates supported Stripe subscription configurations in an isolated Stripe sandbox.
31. **What are the current MVP limitations?**
    Supports USD, monthly billing intervals, quantity 1, tax disabled, free trials, and first-paid-month percentage discounts; single demo workspace account; Render Free tier suspends after 15 minutes of inactivity (30–50s cold start).
32. **What is on the future roadmap?**
    Proration, plan upgrades/downgrades, annual plans, Stripe Tax support, multi-seat tiers, and automated GitHub PR billing regression checks.
