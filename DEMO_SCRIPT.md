# BillPilot — Live Demonstration Script

**URL**: https://billpilot-ai.web.app  
**Demo Account**: `engineering@clouddesk.dev` *(provide password privately via submission form)*

---

## 30-Second Pitch
> "Pricing bugs in subscription billing silently overcharge customers or leak revenue—and unit tests that mock Stripe don't catch configuration mismatches. **BillPilot** lets a team describe their intended billing policy in plain English, configure their proposed Stripe setup independently, and run an automated simulation using **Gemini + Stripe Test Clocks**. It catches the exact dollar discrepancy on real Stripe invoices before release, explains the root cause, and charges **$2 per completed test suite** via Stripe Billing Meters."

---

## 3-Minute Live Demo Flow
1. **Warm-up (30s before presenting)**: Open https://billpilot-ai.web.app so Render wakes from free-tier sleep.
2. **Login & Overview Dashboard (0:00–0:30)**:
   - Sign in as `CloudDesk Engineering` (`engineering@clouddesk.dev`).
   - Point out **Overview** metrics: Total Projects, Completed Test Suites, Failed Financial Checks, and Sandbox-Detected Overbilling (`$5.80`).
3. **Policy vs. Proposed Config (0:30–1:15)**:
   - Open **Simulations → CloudDesk Subscription Lifecycle** (or **New Simulation** → **Load Example**).
   - Highlight that **Billing Policy** promises a **14-day free trial, $29/month, and 20% off the first paid month**, while **Proposed Configuration** intentionally has **Introductory Discount = Disabled**.
   - Show Gemini's **AI-Extracted Rules** and the **3 generated scenarios** (`$0.00`, `$23.20`, `$29.00`).
4. **Financial Report & Invoice Evidence (1:15–2:15)**:
   - Open **Reports → View Report** on completed execution `9231671a-23e6-4a46-860a-9e15fa030624` (or run a live execution if time permits, noting it generates a `$2.00` usage event).
   - Show the deterministic table:
     - Free trial: `$0.00` (**PASS**)
     - First paid invoice: Expected `$23.20` vs Actual `$29.00` → **`+$5.80` Overbilling (FAIL)**
     - Subscription renewal: `$29.00` (**PASS**)
   - Click **Inspect** on the failed row to show the persisted Stripe invoice (`in_1UlpoaSjJxFChmJpbWwNbGRm`) and line items.
   - Show **Hypothetical Financial Impact Estimator** (`$5.80 × 1,000 customers = $5,800` hypothetical exposure).
   - Show **AI Root Cause Analysis** and **Prepare Corrected Test Suite** (before → after diff enabling the 20% first-month discount).
5. **Usage-Based Billing & Stripe Payment (2:15–3:00)**:
   - Open **Usage & Billing** in the sidebar.
   - Show **Usage-Based Billing ($2.00 / completed test suite)**, **Stripe Billing Meter (`billingcrash_completed_test_suites`)**, **Usage History** (`reported`), **Upcoming Invoice Estimate**, and **Stripe Invoice History** showing paid invoice `in_1UlnCUSjJxFChmJp6KGmSLsD` (`$8.00` `PAID`).

---

## Extended 5-Minute Demo Additions
- Show **Projects → CloudDesk SaaS** and **Execution History**.
- Demonstrate **Clarification Workflow** by mentioning how an incomplete policy transitions to `needs_clarification` instead of guessing prices.
- Show **Invoice Details** page (`/billing/invoices/in_1UlnCUSjJxFChmJp6KGmSLsD`) with webhook-verified `paid_at` timestamp and `Copy Invoice ID`.

---

## Fallback Plan (If Live APIs Are Slow)
- **Slow Render Cold Start**: Explain free-tier 30–50s wake-up; retry read-only page load once awake.
- **Slow Stripe Test Clock Simulation**: Start the live execution to show **Execution Progress** (`clock_...`, `sub_...`), then open historical completed execution `9231671a-23e6-4a46-860a-9e15fa030624` (explicitly stating it is a previously completed run).
- **Gemini Rate Limit / Timeout**: Financial verification reports remain 100% accessible independently of Gemini; show existing persisted AI analysis.
- **Delayed Stripe Meter / Webhook**: Show local `UsageEvent` (`reported`) alongside the Stripe `Upcoming Invoice Estimate` async processing notice.
