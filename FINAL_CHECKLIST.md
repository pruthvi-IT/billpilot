# BillPilot — Final Pre-Demo & Submission Checklist

## 1. Live Environment Verification
- [x] **Frontend URL**: https://billpilot-ai.web.app (`200 OK`, SPA `/dashboard` rewrite `200 OK`)
- [x] **Backend Health**: https://billpilot-api-e478.onrender.com/api/v1/health (`200 OK`)
- [x] **Backend Readiness**: https://billpilot-api-e478.onrender.com/api/v1/ready (`{"status":"ready","database":"connected"}`)
- [x] **Database Migrations**: Alembic `5d8e2f1a9b3c (head)` applied on Supabase
- [x] **GitHub Actions CI**: `.github/workflows/ci.yml` (`backend-ci` + `frontend-ci`) passing on `main` (`c3a108b`)

## 2. CloudDesk Demonstration Evidence
- [x] **Demo Execution**: `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` (`completed`)
  - Free trial (`in_1UltBcSjJxFChmJp0dqBVYBC`): `$0.00` (`PASS`)
  - First paid invoice (`in_1UltBoSjJxFChmJpdfKy2wEU`): Expected `$23.20` vs Actual `$29.00` (`+$5.80` Overbilling, `FAIL`)
  - Subscription renewal (`in_1UltCTSjJxFChmJp8a6yqLX6`): `$29.00` (`PASS`)
- [x] **Usage & Payment**: `$2.00` meter event `reported`; metered invoice `in_1UlnCUSjJxFChmJp6KGmSLsD` (`$8.00 USD`, `paid` via verified webhook)

## 3. Security & Submission Hygiene
- [x] No secrets in Git history or `build/web/main.dart.js`
- [x] `DEMO_ACCOUNT_EMAIL` & password stored privately for submission form (never committed)
- [x] All business endpoints protected by HS256 JWT + rate limits

## 4. Event-Day Readiness
- [ ] Pre-warm https://billpilot-ai.web.app 60 seconds before judging slot
- [ ] Keep `6a104e88-dedb-4a4a-ba94-b2ae6bbe22bc` Financial Report open in a backup tab
- [ ] Confirm laptop charger, hotspot backup, and submission deadline
