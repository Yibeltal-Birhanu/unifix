# 1. Architecture

## 1.1 System context

```mermaid
flowchart LR
  S[Student<br/>Flutter] -->|HTTPS /api/v1| API
  T[Technician<br/>Flutter] -->|HTTPS /api/v1| API
  A[Admin<br/>React web] -->|HTTPS /api/v1| API

  API[ASP.NET Core Web API<br/>.NET 10] --> DB[(PostgreSQL 17)]
  API --> OBJ[(Object storage<br/>S3-compatible)]
  API --> OUT[[Outbox worker]]
  OUT --> FCM[FCM push]
  OUT --> SMTP[Email]

  Q[Printed QR label] -. scanned by .-> S
  API -->|facility lookup| Q
```

Three clients, one API, one database. **No client ever talks to PostgreSQL or object
storage directly.** Object storage is reachable only through short-lived signed URLs
issued by the API, so a leaked bucket path is worthless.

## 1.2 Runtime topology

| Environment | Shape | Notes |
|---|---|---|
| Local | `docker compose` — API, Postgres 17, MinIO, MailHog | One command up; seed on first run |
| Staging | 1 API container, managed Postgres, S3 bucket, HTTPS | Same migrations as production |
| Production (pilot) | 2 API replicas behind a reverse proxy, managed Postgres with PITR, S3 + CDN | Stateless API; outbox worker as a separate process |

The API is stateless: JWT in, no server-side session. Refresh tokens live in Postgres.
That means horizontal scaling is a container count, not an architecture change.

## 1.3 Component decisions

| Concern | Decision | Rejected alternative and why |
|---|---|---|
| API style | REST + JSON, `/api/v1` | GraphQL: one client team, no query-shape problem to solve |
| ORM | EF Core 10, code-first migrations, explicit mapping | Dapper-only: too much hand-written SQL for CRUD; EF is enough here |
| Validation | FluentValidation + domain guards in entities | Data annotations only: cannot express cross-field rules like "Rejected requires a reason" |
| Auth | JWT access (15 min) + rotating refresh (30 days) | Cookie-only: mobile clients need bearer tokens |
| Authorisation | Policy-based, one policy per action | Role checks inline: becomes unreadable after ten endpoints |
| Background work | `IHostedService` outbox poller | Hangfire/Quartz: one job, not worth the dependency |
| Real-time | None in MVP; clients poll on focus + pull-to-refresh | WebSockets: push notifications already cover the need |
| Caching | None in MVP except HTTP cache headers on facility lookup | Redis: premature; measure first |
| Logging | Serilog → structured JSON → stdout | File logs: containers |
| Tracing | OpenTelemetry, OTLP exporter | Custom correlation IDs: reinvented |
| Tests | xUnit + Testcontainers (Postgres), Flutter widget tests, Vitest + Playwright | In-memory EF provider: hides real SQL and constraint behaviour |

## 1.4 Multi-tenancy

**Model:** single database, shared schema, `university_id` discriminator.

Three layers, because one is never enough:

1. **Database** — every tenant-owned table carries `university_id`, and composite
   foreign keys (`(report_id, university_id) → reports(id, university_id)`) make a
   cross-tenant reference impossible, even from a buggy query.
2. **Application** — `UniFixDbContext` applies a global query filter
   `e.UniversityId == _tenant.UniversityId` on every `ITenantOwned` entity. The tenant
   comes from the JWT claim `uni`, never from a request body or query string.
3. **Tests** — a dedicated suite creates two universities and asserts that every
   list/detail endpoint returns 404 (not 403 — do not confirm existence) for the other
   tenant's rows. This suite is part of CI, not a manual check.

`SuperAdmin` is the only role with `university_id = null`; it can provision tenants but
cannot read report content. Support access, if ever needed, is an explicit, time-boxed,
audited impersonation feature — not a role.

**Why not schema-per-tenant:** 200+ tenants means 200+ migration targets. Why not
database-per-tenant: operational cost for a pilot. Both remain possible later because
tenancy is already an explicit column rather than an implicit assumption.

## 1.5 Authentication and sessions

```
POST /auth/login
  → verify bcrypt hash (work factor 11, rehash on login if cost changed)
  → access token  : JWT, 15 min, claims: sub, uni, roles[], name
  → refresh token : 256-bit random, returned once, stored as SHA-256 hash
  → refresh token delivered in httpOnly+Secure+SameSite=Strict cookie (web)
    or response body (mobile, stored in flutter_secure_storage)
```

Rules:

- Refresh **rotation**: every refresh issues a new token and marks the old one
  `replaced_by`. Presenting an already-replaced token means theft → revoke the whole
  token family and force re-login.
- Access token lifetime is short enough that revocation delay is acceptable; no
  token blacklist in MVP.
- Passwords: bcrypt, minimum 10 characters, checked against a small common-password
  list. No forced rotation.
- Login throttling: 5 failures per email+IP per 15 minutes → 429 with `Retry-After`.
- Technicians and admins are created by an admin, not self-registered. Students
  self-register only if `university.self_registration_enabled` is true (default true
  for the pilot; the flag exists from day one).
- JWT signing key: 512-bit, from environment/secret store, rotated with a `kid` header.
  Two keys accepted during rotation.

**Future SSO:** add an `ExternalIdentities` table and an OIDC handler; local passwords
stay for technicians. The JWT shape does not change, so no client work.

## 1.6 QR system

### Token format

```
payload : https://unifix.example.com/f/UF-xxxxx-xxxxx-xxxxx-xxxxx  (illustrative host)
token   : UF- + 20 chars of Crockford base32 (excluding I, L, O, U)
entropy : 100 bits
stored  : sha256(token) as bytea, token_hint (last 5 chars), label_pdf bytea
```

- Opaque: contains no database ID, no building code semantics that can be guessed.
- The raw token is never persisted. It is returned once by the generate/rotate call
  and embedded in the generated A6 PDF, which **is** stored (`label_pdf`) so an admin
  can reprint a label without seeing the token again. Seeded rows have no stored PDF
  and return `404 label_not_found` until rotated.
- The payload URL is a deep link (`unifix://f/{token}` fallback on mobile). If the
  app is installed it opens the facility card anonymously; otherwise a lightweight
  web page (`/f/{token}`) shows the room and an "Open in UniFix" link — it never
  allows reporting without login.
- Validation is a single indexed lookup on `token_hash`; no scan of the table. Raw
  tokens are normalised from either a bare code or a scanned `/f/{token}` URL before
  hashing.

### Lifecycle

```
generate → print → active → (damaged / compromised / room renumbered) → revoke → regenerate
```

| Action | Endpoint | Effect |
|---|---|---|
| Generate | `POST /locations/{locationId}/qr` | Revokes any active code for that location, inserts a new one, renders/stores its A6 label, returns the token **once** |
| Download label | `GET /locations/{locationId}/qr/label.pdf` | Stored A6 landscape PDF (420 × 298 pt): university wordmark, room name/code, QR, short code, QR URL |
| Revoke | `POST /locations/{locationId}/qr/revoke` | Sets `is_active=false`, `revoked_at`, reason; old labels now return `410 qr_revoked` |
| Lookup | `GET /facilities/{token}` | Returns facility summary; 404 unknown, 410 revoked, 403 inactive location |
| Metadata | `GET /locations/{locationId}/qr` | Current code id, last-5 hint, created/revoked timestamps — never the token |

Naming note: admin management is under `/locations` (matching the data model), while
`/facilities/{token}` is the anonymous, public resolution endpoint used by the scanner.
They are different resources with different permissions, not a naming inconsistency.

### Abuse controls

- Facility lookup is unauthenticated but rate-limited (30/min/IP) by a global
  `PartitionedRateLimiter` that inspects the `/api/v1/facilities` path. The 31st
  request in a minute gets `429 rate_limited` with `Retry-After: 60`. The response
  carries no tenant-sensitive data beyond building/room/type.
- The same limiter throttles the anonymous identity endpoints per IP: sign-in
  15/min, self-sign-up 10/min, password-reset mail 5/min. Sign-in also keeps the
  per-account lockout (5 failures → 15 minutes), and its errors never reveal
  whether an identifier exists or what state its account is in.
- Scanning does **not** authenticate. Reporting always requires a valid access token;
  the server derives the reporter from the token, never from the payload.
- A revoked token returns `410` with a generic message. It does not reveal whether the
  location still exists.
- One active code per location is a partial unique index. Inside one API instance a
  per-location `SemaphoreSlim` gate plus a monotonic version counter makes a
  simultaneous second rotation fail with `409 qr_rotation_conflict`; across instances
  the unique index produces the same clean 409 instead of two valid labels.

### Offline behaviour and drafts

The MVP scanner requires connectivity to validate a code: when offline it shows an
explicit "You are offline" state with a manual-entry fallback. True offline submission
and background sync are **out of scope**. The form does keep a local draft (text,
selections and up to five photos) in `shared_preferences` plus the app documents
directory, and reuses the original `Idempotency-Key` when restored. A draft belonging
to a different QR token is discarded so a stale room cannot leak into a new scan.

## 1.7 Media pipeline

```
client → POST /reports/{id}/images (multipart, ≤ 10 MB)
  1. size check (streaming, abort early)
  2. magic-byte sniff — jpeg / png / webp only; ignore declared Content-Type
  3. decode with ImageSharp; reject > 40 MP
  4. strip EXIF (GPS, device), auto-orient, resize longest edge to 1600 px
  5. re-encode to JPEG q82, compute sha256
  6. store processed bytes in `media_content.content`, keyed by
     {universityId}/{yyyy}/{MM}/{uuid}.jpg
     (PostgreSQL `bytea`; `IMediaStorage` remains the S3-compatible swap point)
  7. insert `report_media` metadata + storage key
```

- Processed image binaries are stored in Postgres `media_content`; `report_media`
  holds metadata, authorization relationships and a storage key. PostgreSQL
  persistence removes the pilot's persistent-filesystem requirement.
- Reading: `GET /media/{id}` authorises the caller, then 302s to
  `/media/{id}/content?expires=&sig=`. The content endpoint is anonymous: the HMAC over
  media id and expiry is the capability, so a browser `<img>` tag works without a
  bearer token. Links expire after 10 minutes; a tampered signature returns 403.
- Completion evidence is `kind = 'Completion'` and is required before a technician can
  move a report to `PendingVerification` (configurable per category, default on).
- Deleting a report (admin, soft delete) leaves media in place for the retention period;
  a nightly job hard-deletes objects older than 2 years with no parent report.

## 1.8 Notifications

Synchronous write to `notifications`, plus a row in `notification_outbox` per channel.
A background poller drains the outbox with exponential backoff (1 m, 5 m, 30 m, 2 h,
6 h, then `Abandoned`). This gives:

- In-app inbox works even if FCM/email is down.
- Delivery is retryable and observable (`attempts`, `last_error`).
- Adding email or SMS later is a new channel value, not a new code path.

Triggers in MVP: report submitted (→ admins of the responsible department), assigned
(→ technician), status changed (→ reporter, on student-visible transitions), resolved
(→ reporter), rejected (→ reporter), new internal note (→ assignee).

## 1.9 Backend project layout

```
src/
  UniFix.Api/                 controllers, middleware, DI, Program.cs
  UniFix.Application/         use cases (handlers), DTOs, validators, policies
  UniFix.Domain/              entities, enums, invariants, domain events
  UniFix.Infrastructure/      EF Core, repositories, storage, JWT, outbox, email
  UniFix.Contracts/           request/response records shared with tests
tests/
  UniFix.UnitTests/
  UniFix.IntegrationTests/    Testcontainers Postgres, WebApplicationFactory
  UniFix.ApiTests/            HTTP-level permission and tenancy suites
```

Dependency direction: `Api → Application → Domain`, `Infrastructure → Application`.
`Domain` references nothing. Controllers contain no business logic — they translate
HTTP to a handler call and back.

Use cases are one class per action (`SubmitReportHandler`, `AssignReportHandler`,
`ChangeReportStatusHandler`), not a generic repository service. This keeps the status
machine in one place and makes each endpoint's tests obvious.

## 1.10 Client architecture

**Flutter (one repo, two flavors)**

```
lib/
  core/        api client, auth, storage, models, theme, widgets
  student/     home, report form, scanner, my reports, detail, profile
  technician/  task list, task detail, work log, evidence, history
  main_student.dart
  main_technician.dart
```

State: Riverpod. Routing: go_router with an auth guard. HTTP: dio with an interceptor
that refreshes on 401 once and replays the request. Scanner: `mobile_scanner`.
Flavors differ in app id, icon, entrypoint, and bottom navigation — not in business
logic, which lives in `core/`.

**React dashboard**

```
src/
  app/          router, providers, layout, sidebar
  features/     dashboard, reports, facilities, departments, technicians, analytics, users, settings
  components/   ui primitives (shadcn), data-table, status-badge, priority-badge
  lib/          api client, query keys, formatters, auth store
```

TanStack Query owns server state; no Redux. URL is the source of truth for report
filters (`/reports?status=Assigned&building=B&page=2`) so views are shareable and the
back button behaves.

## 1.11 Deployment

- Dockerfile: multi-stage, `mcr.microsoft.com/dotnet/aspnet:10.0`, non-root user,
  `HEALTHCHECK` on `/health/ready`.
- Migrations: applied by a dedicated `migrate` job before the new API revision starts.
  Never `Database.Migrate()` on app startup in production.
- Config: environment variables only; no secrets in the image or repo.
- Reverse proxy terminates TLS; API trusts `X-Forwarded-*` only from the proxy.
- Backups: nightly full + WAL archiving, 14-day PITR window, restore rehearsed once
  before the pilot.
- CI (GitHub Actions): `build → unit → integration (Testcontainers) → API tests →
  docker image → deploy staging`. Production deploy is manual approval.

## 1.12 Observability

| Signal | Implementation |
|---|---|
| Logs | Serilog JSON; every request logs method, path, status, duration, `traceId`, `universityId`, `userId` (no bodies, no tokens) |
| Traces | OpenTelemetry for HTTP + EF Core + S3 calls |
| Metrics | Request rate/latency/errors, outbox backlog, overdue report count, login failures |
| Health | `/health/live` (process), `/health/ready` (DB + storage) |
| Alerts | 5xx rate > 2% for 5 min; outbox backlog > 100 for 15 min; DB connections > 80% |

## 1.13 Security checklist (pilot gate)

- [ ] HTTPS only, HSTS, no mixed content
- [ ] Passwords bcrypt; refresh tokens hashed; no token in logs
- [ ] Authorisation tested per endpoint per role (see `testing-and-pilot.md` §5.4)
- [ ] Tenancy suite green for every list and detail endpoint
- [ ] Upload validation by magic bytes; EXIF stripped; no SVG
- [ ] Rate limits on login, refresh, QR lookup, report creation
- [ ] SQL injection impossible (EF parameterises; no raw string concatenation)
- [ ] CORS allow-list: dashboard origin only; mobile clients unaffected
- [ ] Security headers: `X-Content-Type-Options`, `Referrer-Policy`, CSP on the web app
- [ ] Dependency and container scan in CI
- [ ] Signed URLs expire ≤ 10 min; bucket is private
- [ ] Audit trail immutable (`report_history` trigger verified by a test)

## 1.14 Extension points reserved for later

| Future feature | Hook already present |
|---|---|
| AI triage / classification | `reports.category_id`, `priority`, `description`; add `ai_suggestion jsonb` — no schema rewrite |
| Asset-level tracking | `locations.type = 'Facility'`; add `assets` table keyed to a location |
| Predictive maintenance | `work_updates.minutes_spent`, `report_history` timestamps give the training data |
| Multi-university billing | `universities` + `university_counters`; add `subscriptions` table |
| SSO | `users.password_hash` allows `'!'`; add `external_identities` |
| Offline-first mobile | idempotency keys + local draft store already specified |
| Public status page | `v_report_queue` view, read-only replica |
