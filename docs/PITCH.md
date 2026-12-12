# BillPilot — Hackathon Pitch Deck Script

**Product**: BillPilot  
**Tagline**: *Test tomorrow's billing. Protect today's revenue.*

---

## 15-Second Elevator Pitch
> "One misconfigured Stripe discount or trial rule can silently overbill thousands of customers before anyone notices. **BillPilot** turns plain-English pricing policies into automated **Stripe Test Clock** simulations, catches exact cent-level invoice discrepancies before release, and bills **$2 per completed test suite** on Stripe Billing Meters."

---

## 30-Second Product Introduction
> "Subscription pricing changes are risky—unit tests mock Stripe, and manual Test Clock testing is slow and error-prone. With **BillPilot**, teams enter their intended billing policy separately from their proposed Stripe configuration. Gemini extracts structured rules and lifecycle scenarios, our backend runs real **Stripe Test Clock** simulations asynchronously, and a **100% deterministic minor-unit engine** flags exact overbilling or underbilling on real Stripe invoices—before a single customer is charged."

---

## 3-Minute Complete Presentation
1. **The Problem (0:00–0:35)**:
   - When SaaS companies launch a 14-day free trial, introductory 20% discount, or renewal update, product writes the policy in English while engineering configures Stripe manually.
   - If a discount or trial is misconfigured, teams don't find out until angry support tickets or silent revenue leaks hit production.
2. **The Solution (0:35–1:05)**:
   - **BillPilot** separates **business intent** from **proposed Stripe configuration**.
   - **Gemini** converts the natural-language policy into structured rules and lifecycle scenarios.
   - A durable **PostgreSQL job queue** runs isolated **Stripe Test Clock** simulations across trial, first paid month, and renewal cycles.
   - **Deterministic Python** (zero AI math) compares expected vs. actual Stripe invoice totals in integer minor units.
3. **Live CloudDesk Demonstration (1:05–2:20)**:
   - CloudDesk Engineering promises a 14-day trial, `$29/month`, and **20% off the first paid month**—but disables the introductory discount in their proposed Stripe config.
   - BillPilot simulates all three cycles and flags:
     - Free trial: `$0.00` (**PASS**)
     - First paid invoice: Expected `$23.20` vs Actual `$29.00` → **`+$5.80` Overbilling (FAIL)**
     - Renewal: `$29.00` (**PASS**)
   - Across 1,000 customers, that single bug represents **$5,800 in hypothetical overbilling exposure**.
   - Gemini explains the root cause from the persisted Stripe invoice evidence and prepares a corrected draft in one click.
4. **Usage-Based Monetization & Close (2:20–3:00)**:
   - BillPilot itself runs on **Stripe Usage-Based Billing**: **$2.00 USD per eligible completed test suite** reported via Stripe Billing Meters (`billingcrash_completed_test_suites`), collected through **Stripe Hosted Invoice Pages**, and reconciled via verified webhooks.

---

## 5-Minute Extended Presentation
Include everything in the 3-minute script plus:
- **Ambiguity Gate (0:45)**: Show how missing pricing details trigger `needs_clarification` instead of guessing numbers.
- **Reliability & Architecture (1:30)**: Explain why we moved simulations to an `HTTP 202` + PostgreSQL `SELECT FOR UPDATE SKIP LOCKED` job queue with Stripe checkpoint recovery and why AI never decides `PASS` or `FAIL`.
- **Billing Integrity (0:45)**: Show `Usage & Billing` → Usage History (`reported`), Upcoming Invoice Estimate, and webhook-verified paid invoice `in_1UlnCUSjJxFChmJp6KGmSLsD`.

---

## One-Sentence Closing Statement
> **BillPilot: Test tomorrow's billing, protect today's revenue.**
