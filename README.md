# BillPilot

AI-powered subscription billing simulation and financial regression testing platform.

*Test tomorrow's billing. Protect today's revenue.*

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
- For MVP security, the JWT access token is stored **in memory only** (`AuthSessionManager`) and never persisted to `localStorage` or `sessionStorage`. Refreshing the browser tab clears the in-memory token and redirects to `/login`.
- Path-based URLs (`usePathUrlStrategy`) are enabled; when deploying to Firebase Hosting, configure `firebase.json` with a SPA rewrite (`"source": "**", "destination": "/index.html"`).

### Frontend Testing & Build

```powershell
dart format lib test
flutter analyze
flutter test
flutter build web
```
