# WasteWise Implementation Checklist

- [x] **Phase 1: Project Foundation**
  - [x] Inspected existing workspace and preserved all 4 editorial image assets
  - [x] Scaffolded `backend/` (Node.js + Express + TypeScript + Prisma + PostgreSQL) and `mobile/` (Flutter 3.35 + Riverpod + GoRouter + Dio)
  - [x] Designed and migrated 32-entity normalised PostgreSQL schema with UUIDs, enums, indexes, relations, and soft deletes
  - [x] Implemented exact WasteWise brand palette & reusable Flutter design system components matching the attached design reference
  - [x] Configured Dio API client with Bearer JWT & automatic refresh token rotation

- [x] **Phase 2: Authentication, Profiles & Role Navigation**
  - [x] Register, Login, Refresh Token Rotation, Logout, Forgot/Reset Password OTP, `/auth/me`
  - [x] Role-based onboarding (3 slides), Role Selection (`Join WasteWise as`), Create Account, Profile Editing, Organisation Registration & Verification Submission
  - [x] Server-side RBAC enforcement blocking client-side `ADMIN` self-registration

- [x] **Phase 3: Waste Marketplace & Matching Engine**
  - [x] 3 Waste Recovery Divisions + 3-Bin Source Separation Model categories & types
  - [x] 3-Step `List Waste` wizard (Category 2x2 -> Details -> Photos & Publish) with cloud-storage-ready multipart uploads
  - [x] Material Requirements CRUD & Marketplace (`Available Waste` | `Material Needs`, search & division filter)
  - [x] Deterministic Supply-Demand Matching Engine with scores, distance, explanations, and hazardous authorisation enforcement

- [x] **Phase 4: Collection Operations, Weighing & Tracking**
  - [x] `Request Collection` scheduling screen with truck hero & location/date/time selectors
  - [x] Collector Available Jobs, Accept/Reject assignment, Status transitions with full `CollectionStatusHistory`
  - [x] `Collection Tracking` vertical status timeline, Collection ID copy, Weighing record with discrepancy tracking, Delivery & Delivery Confirmation

- [x] **Phase 5: Commercial Operations & Payments**
  - [x] Material Offers & Negotiation accept/decline flow
  - [x] Transactions with itemized breakdown, collection/transport fees, `PaymentProviderAdapter` abstraction, Manual Payment Confirmation MVP, and digital receipts

- [x] **Phase 6: Resource Recovery & Community**
  - [x] Resource Recovery logging (Recycling, Reuse, Composting, Biogas, Authorised Disposal)
  - [x] `Education` screen matching reference screenshot (filter pills, 3-bin hero card, Natural Ivory article cards)
  - [x] Community Clean-up Campaigns (list & join), Environmental Issue Reporting, Feedback & Complaints

- [x] **Phase 7: Analytics, Impact & Administration**
  - [x] `Our Impact` screen matching reference screenshot (period selector, 2x2 verified metrics, Jan–Jun bar chart)
  - [x] Non-double-counted environmental impact calculation from verified records
  - [x] Protected Admin APIs (`/admin/*`) + Admin Governance Console in Flutter (strictly guarded by `ADMIN` role)

- [x] **Phase 8: Testing, Verification & Render Deployment**
  - [x] Backend TypeScript check (`tsc --noEmit`), build (`tsc`), and 13/13 automated Vitest + Supertest integration tests passing
  - [x] Flutter static analysis (`flutter analyze`) & automated widget/state/validation tests (`flutter test`)
  - [x] Swagger/OpenAPI docs (`/api/docs`), `render.yaml`, `Dockerfile`, `.env.example`, `README.md`, and deployment docs
