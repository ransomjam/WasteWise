# WasteWise Architecture & Engineering Decisions

## 1. Backend Modular Monolith
- **Runtime:** Node.js 22 + Express 4 + TypeScript 5.8 (strict mode).
- **Database:** PostgreSQL 17 with Prisma ORM across **32 normalized relational tables** using UUID primary keys, strict foreign keys, composite unique constraints, enumerated statuses, indexes, and soft deletion (`deletedAt`) on core records.
- **Security & RBAC:**
  - `bcryptjs` (12 salt rounds) password hashing.
  - Short-lived JWT Access Tokens (`15m`) + cryptographically random SHA-256 hashed Refresh Tokens (`30d`) with automatic rotation and reuse detection.
  - Server-side `authenticate` + `authorizeRoles(...)` middleware on every protected endpoint.
  - Client-side `ADMIN` self-registration is strictly rejected by both Zod validation and `AuthService`.
  - Ownership enforcement prevents users from modifying other users' listings, collections, organisations, or transactions.
  - Audit logs (`AuditLog`) capture sensitive operations (user moderation, verification reviews, weighing, payment confirmation).

## 2. Waste Recovery Divisions & 3-Bin Source Separation Model
- **Bin 1 — Recyclable Solids (`DRY_RECYCLABLE`):** Plastics (PET, HDPE), Paper & Cardboard, Aluminium Cans, Glass Bottles, Iron & Steel.
- **Bin 2 — Organic & Agricultural (`ORGANIC_AGRICULTURAL`):** Food Waste, Agricultural Residues, Animal Farm Waste.
- **Bin 3 — Residual Waste (`RESIDUAL`):** Routed strictly to authorised disposal facilities; waste burning is never encouraged.
- **Specialised Waste (`SPECIALISED`):** E-waste & hazardous materials require verified organisations with `isAuthorisedHazardous = true` enforced at both matching and resource recovery endpoints.

## 3. Deterministic Supply-Demand Matching Engine
Implemented in `backend/src/modules/matching/matching.service.ts` (`evaluateMatchScore`):
- Category & waste type match (40 pts)
- Quantity compatibility normalised to kilograms (25 pts)
- Geographic proximity via Haversine distance & city match (25 pts)
- Commercial / price compatibility (10 pts)
- Returns human-readable `explanations[]` for every match and blocks unauthorised hazardous pairing.

## 4. Non-Double-Counted Impact Accounting
Implemented in `backend/src/modules/analytics/analytics.routes.ts` (`computePlatformImpact`):
- Strictly separates collected, delivered, and processed quantities.
- Collections linked to a `ResourceRecoveryRecord` are excluded from the unlinked collected sum so the same waste batch is never counted twice.

## 5. Flutter Mobile Architecture
- **Pattern:** Feature-first clean structure (`app/`, `core/`, `features/`).
- **State & Navigation:** Riverpod (`StateNotifierProvider`, `FutureProvider.autoDispose`) + GoRouter with authentication & role redirects and bottom navigation shell.
- **Networking:** Centralized `ApiClient` (Dio) with automatic Bearer token injection and 401 refresh-token rotation.
- **Design System:** Midnight Forest (`#071A14`), Rich Emerald (`#087A50`), Deep Botanical (`#176B48`), Sage Green (`#B8D4C2`), Natural Ivory (`#F5F5EF`), Charcoal (`#242D29`) matching the exact supplied design reference screenshot.
