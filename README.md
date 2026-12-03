# UniFix — Finalized MVP Blueprint

[![CI](https://github.com/Yibeltal-Birhanu/unifix/actions/workflows/ci.yml/badge.svg)](https://github.com/Yibeltal-Birhanu/unifix/actions/workflows/ci.yml)

**Version:** 1.0 (locked)
**Date:** 2026-11-27
**Status:** Blueprint locked; prototype implemented through the approved-fix feedback loop (Week 6 Slice 1 + student feedback)
**Scope:** Mobile + QR reporting, medium complexity, pilot at Wolaita Sodo University (WSU)

This is the build contract. Anything not written here is out of scope for the MVP.
Where the original concept document was ambiguous, a decision has been made and
recorded below. Changes are made by editing this blueprint and bumping the version —
not by drifting in code.

---

## 1. Locked decisions

| # | Decision area | Locked choice | Why |
|---|---|---|---|
| 1 | Product | UniFix — Smart Campus Operations Platform | Facility-centric, not complaint-centric |
| 2 | Tenancy | **Multi-tenant from day one.** Single database, shared schema, `UniversityId` on every tenant-owned row | Retrofitting tenancy is a rewrite; a discriminator column costs nothing now |
| 3 | First tenant | Wolaita Sodo University (WSU), code `WSU` | Concrete pilot target |
| 4 | Roles | `Student`, `Technician`, `Admin`, `SuperAdmin` | `SuperAdmin` provisions universities; `Admin` is university-scoped |
| 5 | Backend | ASP.NET Core Web API on **.NET 10 LTS**, EF Core 10, Npgsql | Matches team skill; long support window |
| 6 | Database | **PostgreSQL 17**, UUID primary keys, enum statuses | Relational integrity, strong reporting queries |
| 7 | Student + Technician apps | **One Flutter codebase, two flavors** (`student`, `technician`) | Shared auth, models, design system; one CI pipeline |
| 8 | Admin dashboard | **React 19 + TypeScript + Vite**, TanStack Query, Tailwind + shadcn/ui | Fast to build, no SSR requirement |
| 9 | Auth | JWT access token (15 min) + rotating refresh token (30 days, hashed at rest) | Stateless API, revocable sessions |
| 10 | QR payload | `https://<host>/f/{token}` — 100-bit opaque token, SHA-256 hashed at rest, revocable | No internal IDs leaked; codes replaceable |
| 11 | File storage | Object storage (S3-compatible), never in Postgres | Cost, backup size, CDN delivery |
| 12 | Notifications | In-app notification rows + outbox table; FCM push is a later enhancement | Don't couple workflow to a push provider |
| 13 | Delivery | **Walking skeleton in week 1**, then vertical slices | Proves the riskiest integration before polish |
| 14 | Team assumption | 3 developers (1 backend, 1 Flutter, 1 React/full-stack) + part-time design, 8 weeks | Solo variant documented in the plan |

### What changed from the original draft

1. **Tenancy enforced structurally** — composite foreign keys tie every child row to the
   same university as its parent, so cross-tenant references are impossible, not just
   filtered in application code.
2. **Human-readable report reference** — `WSU-2026-000123` via a per-university counter,
   because students and staff will quote it on the phone.
3. **One location tree** — `Buildings` + `Locations` (self-referencing, same-building FK).
   A "facility" is a location that carries a QR code. Floors are a label in the MVP.
4. **Explicit status machine** — every legal transition names its actor and its guard.
   The original listed statuses but no edges.
5. **Added `Withdrawn`** — students can cancel their own report before work starts.
   Cheap to add, removes junk from the queue.
6. **`Reopened` is a state, not an event** — 14-day student window, admin anytime.
7. **SLA fields** — `due_at`, `first_response_at`, `resolved_at`. Without these, "average
   resolution time" in the dashboard is uncomputable.
8. **One active assignment per report** enforced by a partial unique index.
9. **Append-only history** enforced by a database trigger, not convention.
10. **Idempotency key** on report creation (flaky campus wifi → no duplicate reports).
11. **Optimistic concurrency** — two admins cannot silently overwrite each other's
    status change. The walking skeleton uses a microsecond-truncated `updated_at`
    token as `rowVersion` (the DB trigger owns `updated_at`, so the handler reloads
    the row after each write); PostgreSQL `xmin` remains the production-hardening
    target because it needs no application-side reload.
12. **Media kinds** — `Problem` vs `Completion`, EXIF stripped, magic bytes validated.
13. **API is versioned** (`/api/v1`), errors follow RFC 9457, list endpoints use cursor
    pagination.
14. **Analytics definitions fixed** in advance so the dashboard and the report agree.

---

## 2. Document map

| File | Contents |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | System context, components, tenancy, auth, QR lifecycle, media, deployment, security |
| [`docs/domain-model.md`](docs/domain-model.md) | ERD, entities, invariants, status machine, permission matrix, SLA and metric definitions |
| [`docs/api.md`](docs/api.md) | Conventions, endpoint catalogue, request/response contracts for the core flows |
| [`docs/delivery-plan.md`](docs/delivery-plan.md) | Repo layout, 8-week plan, definition of done, risks, cut list |
| [`docs/testing-and-pilot.md`](docs/testing-and-pilot.md) | Test strategy, golden-path acceptance script, permission/tenancy tests, pilot rollout and success metrics |
| [`docs/screens.md`](docs/screens.md) | Route map for all three clients, per-screen endpoints and required states, status labels, design tokens |
| [`db/schema.sql`](db/schema.sql) | Executable PostgreSQL DDL — the single source of truth for the data model |
| [`db/seed.sql`](db/seed.sql) | WSU reference data, demo users, facilities, QR tokens, demo reports |
| [`db/migrations/`](db/migrations/) | Idempotent deltas replayed on boot to upgrade an existing prototype database |
| [`scripts/`](scripts/) | End-to-end API smoke harnesses; `scripts/README.md` lists prerequisites and environment overrides |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | CI on every push/PR: .NET tests against seeded Postgres, web lint/build, Flutter analyze/test |

Read order for a new developer: this file → `architecture.md` → `domain-model.md` →
`api.md` → `screens.md` → `db/schema.sql` → `delivery-plan.md` → `testing-and-pilot.md`.

---

## 2.1 Prototype implementation status

The walking skeleton and weeks 1–3 are implemented. The API and both clients run
locally; `RUNNING.md` has the commands and demo accounts. Implemented slices:

- Auth: login, refresh rotation, logout, self-registration, password reset, lockout,
  change password.
- Identity admin: tenant provisioning (SuperAdmin), user creation/role/password/
  deactivation (Admin and SuperAdmin), tenant-scoped queries.
- Reports: submission, role-scoped list/detail, assignment, status transitions with
  concurrency token, feedback and analytics overview.
- Facilities (week 2): building/location CRUD with a real facility tree, A6 printable
  QR labels (PDF rendered at generation and stored for reprints), one-time token
  display, rotation/revocation with `409 qr_rotation_conflict` on parallel rotation,
  anonymous scan resolution with per-IP rate limiting, Flutter deep links and scanner
  states, admin QR management screens.
- Reporting (week 3): idempotent submission from manual and scanned entry points,
  photo pipeline (magic-byte sniffing, EXIF strip, downscale-only JPEG), HMAC-signed
  10-minute media URLs, local draft with key reuse, duplicate hint, list/detail
  filters and student timeline.
- Tenancy: composite FKs, EF global query filters, integration tests across two
  tenants, append-only `report_history` test and QR invariants.

Weeks 4 and 5 are implemented (administration and the technician mobile workflow).
Week 6 Slice 1 adds the Admin verification queue and the approve / return-to-work
decisions; the technician's completion photo and the student's "Is the problem solved?"
feedback now form one closed loop. The remaining Week 6 slices and Weeks 7–8 are still
blueprint scope. Routes whose features are not built yet render an explicit
"arrives in week N" placeholder rather than a broken page.

The Week 6 end-to-end smoke is in `scripts/week6_verification_smoke.ps1`, and
`.github/workflows/ci.yml` runs the unit, integration, web and mobile checks on every
push and pull request.

## 3. The one acceptance criterion

> A single report must travel from **student submission** to **verified resolution**
> through every role and every screen, with zero manual database edits, and the full
> history must be visible afterwards.

Everything else in the MVP exists to make that sentence true. If a feature does not
serve it, it is in the cut list (`docs/delivery-plan.md` §4.7).

---

## 4. Five assumptions to confirm before week 1

These are the only decisions that would materially change the build. Confirm them; if
any is wrong, the affected sections are named so the edit is small.

| # | Assumption | If wrong, change |
|---|---|---|
| A1 | WSU is the pilot tenant and can provide a real building/room list for 2 academic buildings, 1 dormitory, 1 library | `db/seed.sql` only |
| A2 | Students have smartphones with cameras and can install an APK / use Play Store internal testing | `docs/architecture.md` §1.6 (add web-only reporting fallback) |
| A3 | Technicians have Android smartphones and campus wifi or mobile data | `docs/delivery-plan.md` §4.5 (offline queue becomes mandatory, not optional) |
| A4 | The university can supply an SMTP sender and a domain for `https://unifix.<domain>` | `docs/architecture.md` §1.8, §1.11 |
| A5 | No single sign-on (SSO) requirement in the pilot; local accounts are acceptable | `docs/architecture.md` §1.5 (add OIDC adapter, keep local accounts for technicians) |

---

## 5. Non-goals for the MVP

AI classification, predictive maintenance, IoT sensors, GPS, auto-scheduling,
integration with existing university systems, multi-language UI beyond English
(Amharic strings are a stretch goal), offline-first sync, and asset-level tracking
(individual projectors, pumps). Each has a documented extension point so it can be
added without a rewrite — see `docs/domain-model.md` §2.9.
