<p align="center">
  <img src="frontend/src/assets/Dormora_Logo.jpg" width="72" alt="Dormora house logo">
</p>
<h1 align="center">Dormora</h1>
<p align="center"><strong>Find your space. Track your rent.</strong><br>
Dorm rental management and property listings for web and mobile</p>

<p align="center">
  <a href="#rental-workflow">Rental workflow</a> ·
  <a href="#workspaces">Workspaces</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#local-development">Local development</a> ·
  <a href="#documentation">Documentation</a>
</p>

<p align="center">
  <img src="frontend/src/assets/dormora-hero-laptop.png" width="720" alt="Dormora rent records displayed on a laptop and phone">
</p>

Dormora connects renters and property owners from the first inquiry through the last rent payment. Renters can see which room they were assigned, what they agreed to pay, and which payments the owner has recorded.

## Rental workflow

1. **Discover a dorm.** Browse photos, compare monthly rent, and filter for available rooms.
2. **Ask the owner.** Send an inquiry and discuss details in a private conversation. Accepting an inquiry leaves room assignment as a separate decision.
3. **Start a tenancy.** The owner assigns a room and records the move-in date, agreed rent, and monthly due day.
4. **Track the balance.** The owner creates a monthly charge and records full or partial payments. The renter can review individual entries and the remaining balance.

> **Payment example** — For ₱5,673 in monthly rent, a recorded payment of ₱2,000 leaves ₱3,673 outstanding. Dormora tracks payments confirmed by the owner. It does not transfer money or verify bank transactions.

## Workspaces

| Role | What the workspace supports |
| --- | --- |
| **Renter** | Discover dorms, follow inquiries, review current and previous rentals, and check monthly payment history. |
| **Property owner** | Maintain listings and availability, reply to renters, manage tenancies, and reconcile rent charges. |
| **Security administrator** | Review sign-in activity, lockouts, IP restrictions, and audit events. Inspect user and property directories with read-only access. |

## Architecture

<p>
  <img alt="React" src="https://img.shields.io/badge/React-20232A?logo=react">
  <img alt="Vite" src="https://img.shields.io/badge/Vite-635BCE?logo=vite&logoColor=white">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white">
  <img alt="FastAPI" src="https://img.shields.io/badge/FastAPI-087260?logo=fastapi&logoColor=white">
  <img alt="Python" src="https://img.shields.io/badge/Python-306998?logo=python&logoColor=white">
  <img alt="PostgreSQL" src="https://img.shields.io/badge/PostgreSQL-336791?logo=postgresql&logoColor=white">
</p>

The [React web client](frontend/src/) and [Flutter app](mobile/lib/) share one [FastAPI backend](backend/app/). The backend checks account roles and sessions, applies rental rules, and stores records in PostgreSQL.

~~~mermaid
flowchart LR
    Web[React + Vite] --> API[FastAPI]
    Mobile[Flutter + Dart] --> API
    API --> DB[(PostgreSQL)]
    API --> Captcha[Google reCAPTCHA]
    API --> Mail[Email OTP via SMTP]
~~~

### Account security

Sign-in uses Google reCAPTCHA and email verification codes. The server checks sessions and signed CSRF tokens. Administrators can filter audit history by event, username, IP address, and Philippine time. The [security monitor](backend/app/security_monitor.py) runs separately, and the dashboard displays its saved findings.

## Local development

These Windows PowerShell commands assume a configured development environment. For a new machine, start with the [backend setup guide](documentation/Dormora_Backend_Setup_Guide_Steps_1-7.pdf) and [database notes](documentation/Dormora_Database_Steps_Log.pdf). Use the current ports below if older examples differ.

You’ll need PostgreSQL with the project schema, a Python virtual environment in `backend/.venv`, and local configuration for sessions, CSRF, reCAPTCHA, and SMTP. Use Node.js and npm for web development, or Flutter and the Android SDK for Android.

> **Local testing** — Keep the API on loopback. Registration writes database records and sends real email codes. Use fictional data and an inbox you control. Keep credentials out of Git.

### 1. Start the shared API

Start PostgreSQL, then run from the repository root.

~~~powershell
cd backend
.\.venv\Scripts\python.exe -m app.local_functionality_runner
~~~

Check [API health](http://localhost:8100/api/health) and [database connectivity](http://localhost:8100/api/health/db). Leave this terminal open.

### 2. Choose a client

**Web** · Open a second terminal at the repository root. Run `npm.cmd ci` on first setup or after dependency changes.

~~~powershell
cd frontend
npm.cmd ci
npm.cmd run dev -- --port 5173 --strictPort
~~~

Open [localhost:5173](http://localhost:5173). If set, `VITE_DORMORA_API_BASE_URL` in `frontend/.env.local` should point to `http://localhost:8100`.

**Android** · Connect an authorized USB debugging device. The launcher reads the public reCAPTCHA site key from `frontend/.env.local` and forwards port 8100 over ADB.

~~~powershell
cd mobile
flutter pub get
dart run tool/check_connection.dart
.\run-local.ps1
~~~

See the [mobile development guide](mobile/README.md) for device selection, Chrome, and port cleanup.

### 3. Verify changes

| Working directory | Checks |
| --- | --- |
| `frontend/` | `npm.cmd run lint` and `npm.cmd run build` |
| `mobile/` | `flutter analyze` and `flutter test` |

## Documentation

**IT107 · Jherick Peñalosa** · Developed and defended as an academic project, then extended with a Flutter client.

- [Final project documentation (Word)](Dormora_IT107_Final_Documentation_Jherick_Penalosa.docx)
- [Development progress summary (PDF)](documentation/Dormora_Development_Progress_Summary.pdf)
- [Frontend implementation log (PDF)](documentation/Dormora_Frontend_File_Log.pdf)
