# WasteWise — Circular Economy & Resource Recovery Platform

WasteWise is a production-ready digital waste management and resource recovery marketplace connecting **Waste Producers**, **Collectors / Transporters**, **Recyclers / Manufacturers**, **Compost & Biogas Producers**, **Farmers / Artisans / Buyers**, **Community Participants**, and **Administrators**.

---

## Repository Structure

```text
WasteWise/
├── assets/          # Original editorial photography assets
├── backend/         # Node.js + Express + TypeScript + Prisma + PostgreSQL API
│   ├── prisma/      # 32-entity normalised PostgreSQL schema, migrations, seed
│   ├── src/         # Modular monolith (auth, users, orgs, waste, marketplace, matching, collections, transactions, recovery, education, campaigns, notifications, feedback, analytics, admin)
│   ├── tests/       # Vitest + Supertest integration & RBAC security test suite
│   ├── Dockerfile
│   └── render.yaml  # Render Blueprint (Web Service + PostgreSQL)
├── mobile/          # Flutter 3.35+ mobile app (Riverpod, GoRouter, Dio, fl_chart)
│   ├── assets/images/
│   ├── lib/
│   └── test/        # Flutter widget, state management, validation & domain tests
└── docs/            # Architecture decisions, Render deployment guide & checklist
```

---

## Quick Start (Local Development)

### 1. Backend API & PostgreSQL

```bash
cd backend
cp .env.example .env
# Update DATABASE_URL in .env to point to your PostgreSQL database
npm install
npx prisma generate
npx prisma migrate deploy
npm run prisma:seed
npm run dev
```

- **Health Check:** `GET http://localhost:4000/health`
- **Swagger / OpenAPI Docs:** `http://localhost:4000/api/docs`
- **Run Backend Tests:** `npm test`
- **Typecheck & Build:** `npm run typecheck && npm run build`

#### Seeded Demo Accounts (Password: `WasteWise!2026`, Admin: `AdminWasteWise!2026`)
| Role | Email |
| :--- | :--- |
| Waste Producer | `jam@wastewise.app` |
| Collector / Transporter | `collector@wastewise.app` |
| Recycler / Manufacturer | `recycler@wastewise.app` |
| Compost / Biogas Producer | `compost@wastewise.app` |
| Buyer / Farmer / Artisan | `buyer@wastewise.app` |
| Community Participant | `community@wastewise.app` |
| Administrator | `admin@wastewise.app` |

### 2. Flutter Mobile Application

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000/api/v1
```

> Use `http://localhost:4000/api/v1` for iOS Simulator / Web, `http://10.0.2.2:4000/api/v1` for Android Emulator, or your live Render URL (`https://wastewise-api.onrender.com/api/v1`) for staging/production builds.

---

## Documentation

- [Architecture Decisions](docs/ARCHITECTURE.md)
- [Render Production Deployment Guide](docs/DEPLOYMENT.md)
- [Implementation Checklist](docs/CHECKLIST.md)

---

## External Integrations Requiring Production Credentials

The application works end-to-end immediately with local PostgreSQL. To enable external cloud services in production, configure these environment variables (see `backend/.env.example`):

1. **Cloudflare R2 (`STORAGE_PROVIDER=r2`)**: Set `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET_NAME`, and `R2_PUBLIC_URL` so uploaded waste photos, weighing slips, and delivery evidence persist in Cloudflare R2 object storage (zero egress fees, never stored on Render's ephemeral disk). Cloudinary is also supported as an alternative.
2. **Firebase Cloud Messaging (FCM)**: Add `FIREBASE_SERVICE_ACCOUNT` in Render and place `google-services.json` (`mobile/android/app/`) and `GoogleService-Info.plist` (`mobile/ios/Runner/`) to activate live mobile push delivery.
3. **Payment Gateway Plugin**: MVP uses an explicit `MANUAL` payment confirmation adapter (`AWAITING_CONFIRMATION` -> `CONFIRMED` on verified receipt). Implement `PaymentProviderAdapter` in `backend/src/modules/transactions/transactions.routes.ts` for MTN Mobile Money, Orange Money, Paystack, or Stripe when merchant credentials are ready.
4. **Transactional Email / SMS OTP**: Wire an SMTP / Resend / Twilio provider into `AuthService.forgotPassword` to deliver reset OTPs in production (`devOtp` is stripped automatically when `NODE_ENV=production`).
