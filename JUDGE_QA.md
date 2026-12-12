# BillPilot — Judge Q&A

1. **What problem does BillPilot solve?**
   It catches subscription billing configuration discrepancies (like missing promotional discounts, wrong trial durations, or incorrect renewal prices) in an isolated Stripe sandbox before they reach production customers.

2. **Who is the target customer?**
   Global SaaS, subscription software, fintech, and release/QA engineering teams (especially in the US, UK, and Europe) shipping new pricing plans or promotional offers.

3. **Why would customers pay for this?**
   A single missed introductory discount or trial misconfiguration across hundreds of subscribers costs far more in refunds, churn, and support overhead than $2 per pre-release validation suite.

4. **Why is AI necessary?**
   Product and finance teams write pricing requirements in natural language. Gemini converts unstructured policies into structured rules, flags missing or contradictory requirements, drafts lifecycle scenarios, and explains verified discrepancies in plain English.

5. **Why not use Stripe Test Clocks directly?**
   Stripe Test Clocks provide the time-advancement primitive, but engineers still have to manually script customers/prices/coupons, advance clocks per cycle, parse invoices, and compare totals by hand. BillPilot automates the entire workflow from business policy to evidence-backed report.

6. **How is BillPilot different from manual regression testing?**
   Manual tests hardcode assumptions and often mock Stripe. BillPilot derives expectations independently from the business policy, simulates against real Stripe sandbox APIs, and compares real Stripe invoices.

7. **How does BillPilot verify financial correctness?**
   Using a pure Python deterministic assertion engine (`financial_assertion_engine.py`) that compares expected vs. actual invoice totals in integer minor units (`actual_amount_minor - expected_amount_minor`) with zero floating-point math.

8. **What prevents AI hallucinations from affecting financial results?**
   Gemini never computes authoritative expected amounts and never decides `PASS` or `FAIL`. Deterministic Python calculates expected amounts from validated rules and evaluates actual Stripe invoices independently.

9. **How does BillPilot use Stripe?**
   It uses Stripe Test Clocks, Customers, Products, Prices, Coupons, Subscriptions, and Invoices for isolated simulations, plus Stripe Billing Meters (`billingcrash_completed_test_suites`), Hosted Invoice Pages, and verified Webhooks for BillPilot's own usage-based monetization.

10. **How does usage-based monetization work?**
    BillPilot records 1 usage unit (`$2.00 USD`) per eligible completed test suite execution (whether assertions pass or fail). Policy edits, Gemini analysis, scenario generation, cancelled/infra-failed runs, and report viewing are never billed.

11. **How do you prevent duplicate charges?**
    `usage_events` enforces unique constraints on both `execution_id` and `stripe_event_identifier`, `test_results` enforces a unique constraint on `(execution_id, scenario_id, assertion_key)`, `webhook_events` deduplicates by Stripe `event_id`, and the UI prevents duplicate submissions and hides `Pay Invoice` on previews or paid invoices.

12. **How do you protect customer data?**
    Stripe secret keys, webhook secrets, Gemini keys, and database credentials live strictly on the FastAPI backend. Business APIs require short-lived HS256 JWTs, CORS is restricted to the Firebase Hosting origins, and Flutter stores tokens in tab-scoped `sessionStorage` without collecting raw card details.

13. **Can BillPilot test production application code?**
    No—in the MVP, BillPilot validates supported Stripe subscription configurations in an isolated Stripe sandbox. It does not execute arbitrary customer application code or guarantee complete production correctness.

14. **How would BillPilot scale?**
    Stateless FastAPI workers behind a load balancer, async task queues for long-running Test Clock simulations, and Supabase/PostgreSQL connection pooling.

15. **What are the current limitations?**
    MVP scope supports USD, monthly billing intervals, quantity 1, tax disabled, free trials, and first-paid-month percentage discounts; Render Free tier has 30–50s cold starts after idle periods.

16. **How would you acquire international customers?**
    Developer-first distribution via Stripe App Marketplace / developer communities, technical content around Stripe billing regression testing, and self-serve sandbox onboarding for US/UK/EU SaaS teams.

17. **Is the $2 pricing validated?**
    No—$2 per completed test suite is a proposed hackathon business model for demonstration, not validated market demand.

18. **What would you build next?**
    Proration, plan upgrades/downgrades, annual billing, multi-seat quantities, Stripe Tax support, and a GitHub Action that runs BillPilot suites automatically on pricing config PRs.

19. **How does the product handle failed simulations?**
    Infrastructure-failed or cancelled executions are marked `failed`/`cancelled`, never reported as financially `passed`, and never billed.

20. **What happens when Stripe or Gemini is unavailable?**
    If Gemini fails or hits quota, deterministic financial verification and persisted reports remain fully accessible; if Stripe or the backend is unreachable, typed error states allow safe retries without duplicating mutations.
