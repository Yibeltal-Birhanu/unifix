# 4. Delivery plan

## 4.1 Team and cadence

Assumed team: **3 developers** — one backend (.NET/Postgres), one Flutter, one
React/full-stack — plus a part-time designer and a university contact who can answer
questions about buildings, departments and approval rules within 48 hours.

- 8 weeks, 5 working days each, one-week sprints.
- Daily 15-minute stand-up; Wednesday mid-sprint check; Friday demo to the university
  contact (even if it is a screen share of staging).
- Every Friday: staging deploy from `main`. If staging is broken on Friday, the sprint
  failed regardless of what was built.

The plan is ordered so that **the riskiest integration is proven first** (week 1), and
every week ends with something a non-developer can look at.

## 4.2 Repository layout

```
unifix/
  README.md
  docs/                          this blueprint
  db/
    schema.sql
    seed.sql
  src/
    UniFix.Api/
    UniFix.Application/
    UniFix.Domain/
    UniFix.Infrastructure/
    UniFix.Contracts/
  tests/
    UniFix.UnitTests/
    UniFix.IntegrationTests/
    UniFix.ApiTests/
  mobile/                        Flutter, two flavors
    lib/core/
    lib/student/
    lib/technician/
    lib/main_student.dart
    lib/main_technician.dart
  web/                           React dashboard
    src/app/
    src/features/
    src/components/
    src/lib/
  scripts/                       API smoke harnesses (need a running API)
  .github/workflows/ci.yml       build + unit/integration/web/mobile checks
  docker-compose.yml             local API + Postgres stack
  src/UniFix.Api/Dockerfile      API image used by compose
```

One repository, four deliverables. A monorepo is the right call for a three-person team:
one pull request can change the API contract, both clients and the docs together.

## 4.3 Branching and migrations

- Trunk-based: short-lived branches (`feat/qr-rotation`), squash-merged into `main`.
- `main` is always deployable. CI runs on every push and on every PR.
- EF migrations: one migration per PR, named for intent
  (`AddReportDueAt`), never edited after merge. Destructive changes need a two-step
  migration (add → backfill → drop in a later release).
- API changes that break clients: add the new field/endpoint, ship clients, remove the
  old one in the next sprint. `docs/api.md` is updated in the same PR.
- Feature flags for anything incomplete that reaches `main` (e.g.
  `Features:PushNotifications`).

## 4.4 Definition of done

A story is done when **all** of these are true:

1. Code reviewed by one other developer; no `TODO` without a ticket.
2. Unit tests for the handler/business rule; integration test for the SQL path.
3. Migration applies cleanly to a fresh database **and** to a copy of staging.
4. Endpoint documented in `docs/api.md`; request/response examples match reality.
5. UI has loading, empty, error and offline states — not just the happy path.
6. Permission check present and covered by a negative test.
7. Deployed to staging and exercised by someone other than the author.
8. Audit/history row written where the workflow requires it.

## 4.5 Phase plan

### Phase 0 — Walking skeleton (days 1–3)

The point is to prove the whole stack talks to itself before building features.

| Deliverable | Detail |
|---|---|
| Repo + CI | Solution, Flutter app, React app, GitHub Actions running `dotnet test` and `npm run build` |
| Local stack | `docker compose up` → API + Postgres + MinIO + MailHog; `schema.sql` + `seed.sql` applied |
| Vertical slice | `POST /auth/login` → `POST /reports` → `GET /reports` with a real JWT and real Postgres |
| One screen each | Flutter login + list; React login + table |
| Staging | Deployed, seeded, reachable over HTTPS |

**Exit:** a seeded student can log in on both clients and see their report. If this
takes longer than three days, the estimate for the rest of the project is wrong and the
scope should be cut before week 1, not in week 6.

### Week 1 — Identity, tenancy, administration basics

- Auth complete: login, refresh rotation, logout, password reset, lockout.
- `SuperAdmin` tenant provisioning; `Admin` user management (create technician/admin).
- Global query filters + the tenancy test suite (two universities, every endpoint).
- Flutter: app shell, routing guard, token refresh interceptor, secure storage.
- React: layout, sidebar, auth guard, route structure, design tokens.
- Audit: `report_history` immutability test.

**Exit:** all three clients log in against staging; a second tenant exists and cannot
see WSU data (proven by tests, not by clicking).

### Week 2 — Facilities and QR

- Buildings and locations CRUD; room picker endpoint.
- QR generate / rotate / revoke; SHA-256 storage; one-active index.
- A6 label PDF with logo, room name, QR, short code.
- `GET /facilities/{token}` with 404/410/403 semantics and rate limiting.
- Flutter scanner (student flavor) with permission handling and invalid-code states.
- React facility tree, QR modal (token shown once), label download.

**Exit:** print a label, scan it, land on Room 204. Revoke it, scan again, get a clear
"this code has been replaced" message. Rotate and scan the new one.

### Week 3 — Reporting

- Report creation from manual selection and from a scanned facility, with idempotency.
- Image upload: validation, EXIF strip, resize, storage, signed URL read.
- Student home with counts; my reports list with status filters; detail with timeline.
- Draft state in the app (not the API).
- Duplicate hint: warn if an open report exists for the same location + category.

**Exit:** a student submits a report with a photo from both entry points; it appears in
the admin queue with the correct room, category and due date.

### Week 4 — Administration workflow

- Report queue: search, filters (status, building, category, priority, overdue), cursor
  pagination, saved view in the URL.
- Report detail: photos, timeline, assignment panel, priority override with reason.
- Assign department + technician; reject with reason; withdraw handling.
- Status transition endpoint with the full transition table and `rowVersion`
  concurrency (prototype: microsecond `updated_at`; production target: `xmin`).
- Dashboard KPI cards (submitted, open, overdue, resolved).

**Exit:** admin triages a new report, assigns IT, the technician sees it. Two admins
editing the same report simultaneously → the second gets a clear 409, not silent
overwrite.

### Week 5 — Technician application

- Task list sorted by overdue then due date; pull to refresh.
- Task detail: location, problem, photos, history, contact-free navigation.
- Accept task, add notes, log time, put on hold with reason, resume.
- Completion evidence upload; submit for verification.
- Work history (completed tasks).

One role-aware Flutter app serves students and technicians; admins stay on the web
dashboard. Week 5 itself ended at `PendingVerification`; Week 6 Slice 1 now continues
from that state in the Admin web dashboard. Notifications, deep links and offline retry
remain outside that slice; student feedback was added later in Week 6.

**Exit:** technician takes the assigned report from `Assigned` to
`PendingVerification` with a completion photo, using only the phone.

### Week 6 — Verification, feedback, notifications

**Slice 1 (done):** Admin verification queue at `/verification` with a forced
`PendingVerification` filter, completion photos, history and internal work notes;
`POST /reports/{id}/resolve` and `POST /reports/{id}/return-to-work` with required
`rowVersion` and a mandatory reason for the return. No migration was needed.

**Feedback loop (done):** the technician's completion photo, the admin's approval and
the reporter's 1–5 rating + comment use the existing `submit`, `resolve` and `feedback`
endpoints. `hasFeedback` on the report list DTO clears the student's prompt after an
answer. No new table or workflow engine was added.

Remaining slices (not part of Slice 1):

- Reopen (student ≤ 14 days, admin anytime) and the re-triage path.
- In-app notifications + badge counts; notification triggers wired to the outbox.
- FCM push for Android; deep links into the right screen.
- Offline draft queue with idempotent retry (flagged, can slip to week 7).

**Exit:** the golden path in `testing-and-pilot.md` §5.3 passes end to end on staging with
three real devices.

### Week 7 — Analytics and hardening

- Analytics: overview, breakdown by category/building/department, 30-day trend.
- CSV export of the filtered report list.
- Rate limits, security headers, CORS allow-list, upload fuzzing.
- Performance pass against the targets in `testing-and-pilot.md` §5.8.
- Accessibility pass on the dashboard (keyboard, contrast, labels).
- Error monitoring and alert rules live.

**Exit:** golden path + full permission matrix + tenancy suite green in CI; p95 latency
within target on seeded data.

### Week 8 — Pilot preparation

- Load the real WSU building/room list; generate and print labels for the pilot areas.
- Train 2 admins, 3 technicians, ~20 students (30-minute sessions, one page each).
- Bug bash with people who have never seen the app.
- Runbook: how to rotate a QR, reset a password, reassign a stuck report, restore a backup.
- Demo script and slides for the university.
- Go/no-go review.

**Exit:** go/no-go checklist signed; support channel and escalation names agreed.

## 4.6 Risks

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | Real building/room data arrives late or is inconsistent | High | High | Week 2 deadline for the list; CSV importer + validation report; pilot limited to 4 buildings |
| R2 | QR labels are damaged or removed | High | Medium | Cheap reprint; admin rotation takes 30 seconds; short code under the QR for manual entry |
| R3 | Low student adoption | Medium | High | QR at the point of problem; 3-tap flow; posters; measure QR adoption weekly |
| R4 | Technicians are uncomfortable with smartphones | Medium | High | Large touch targets, Amharic labels, in-person training, a "call the office" fallback |
| R5 | Campus connectivity gaps | High | Medium | Offline drafts, retry with idempotency, small payloads, image compression |
| R6 | Cross-tenant data leak | Low | Critical | Composite FKs + query filters + CI tenancy suite; no SuperAdmin report access |
| R7 | Scope creep ("can it also do…") | High | High | This document's cut list; changes go through a written change note and a version bump |
| R8 | One developer unavailable | Medium | High | Trunk-based small PRs, no single-owner modules, runbook, pairing on QR and workflow |
| R9 | Photo storage growth | Low | Low | 1600 px cap, JPEG q82, 2-year retention job |
| R10 | University approval/IT procurement delays hosting | Medium | High | Staging on a cheap cloud host from week 1; production decision by week 5 |
| R11 | Push notifications blocked on Chinese Android OEMs | Medium | Low | In-app inbox is the source of truth; push is an enhancement |

## 4.7 Cut list (in order)

If the schedule slips, cut from the top. Do not cut from the bottom.

1. 30-day trend chart (keep the KPI cards).
2. CSV export.
3. FCM push (keep in-app notifications).
4. Offline draft queue (require connectivity).
5. QR label PDF (ship a PNG the admin prints).
6. Amharic localisation (English only).
7. Analytics breakdown by department (keep by category and building).

**Never cut:** tenancy isolation, the status machine, history/audit, the technician
verification step, or permission tests. Those are the product.

## 4.8 Solo-developer variant

One person, 12 weeks, same architecture, reduced surface:

- **Single Flutter app** with a role switch after login instead of two flavors.
- Admin dashboard: report queue, detail, assignment, facilities, QR, and three KPI
  cards. No trend chart, no CSV, no user management beyond a seed script.
- Notifications: in-app only; email via SMTP for assignment and resolution.
- No offline queue, no FCM, no label PDF.
- Weeks: 1 skeleton+auth, 2–3 facilities/QR, 4–5 reporting, 6–7 admin workflow, 8–9
  technician, 10 verification+feedback, 11 hardening, 12 pilot prep.

The order does not change. Only the number of things built per week changes.

## 4.9 What "pilot-ready" means

Not "all features done". It means:

- The golden path works on a real phone, on campus wifi, with real photos.
- An admin who has never seen the system can triage a report after a 10-minute demo.
- A technician can complete a task without calling a developer.
- A QR label survives being printed, laminated and stuck to a door.
- There is a named person to call when something breaks, and a runbook for the five
  most likely failures.
- The tenancy and permission suites are green.
