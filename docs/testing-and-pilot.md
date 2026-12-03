# 5. Testing and pilot

## 5.1 Test strategy

| Layer | Tool | What it covers | Target |
|---|---|---|---|
| Unit | xUnit | Status machine, SLA calculation, permission handlers, validators, reference numbers | Every rule in `domain-model.md` §2.3 and §2.4 has a test |
| Integration | xUnit + Testcontainers (real Postgres) | EF mappings, composite FKs, partial unique indexes, triggers, query filters | Every migration path and constraint |
| API | `WebApplicationFactory` + real DB | HTTP contracts, auth, roles, tenancy, idempotency, concurrency | Every endpoint in `api.md` §3.2 |
| Flutter | `flutter_test`, `integration_test` | Report form validation, scanner states, offline draft, role routing | Critical screens only |
| Web | Vitest + Playwright | Login, report queue filters, assignment dialog, verification flow | Golden path + filters |
| Manual | Device matrix | Camera, permissions, printing, real photos | Before pilot |

Coverage is not a target. **Every status transition and every permission denial has a
test** — that is the target. A line-coverage number can be high while the workflow is
broken.

Two rules that keep the suite honest:

- Integration tests run against real PostgreSQL, never the in-memory provider. The
  constraints (partial unique indexes, composite FKs, append-only trigger) are the
  things most likely to break and the in-memory provider cannot see them.
- Every bug fixed gets a regression test in the same PR, named after the bug.

## 5.2 Test data

`db/seed.sql` provides one tenant with six reports spanning `Submitted`, `UnderReview`,
`Assigned`, `InProgress`, `OnHold` and `Resolved`, plus one assignment per active
report and a full history trail. The tenancy suite adds a second tenant
(`00000000-0000-0000-0000-000000000002`, code `TST`) with its own building, report and
user.

Credentials: every seeded account uses `Passw0rd!`.

| Account | Role | Use |
|---|---|---|
| `admin@wsu.edu.et` | Admin | Dashboard, assignment, verification |
| `tesfaye.tech@wsu.edu.et` | Technician (Electrical) | Task list, hold/resume |
| `yohannes.tech@wsu.edu.et` | Technician (IT) | Golden path completion |
| `meseret.tech@wsu.edu.et` | Technician (Plumbing) | Second department |
| `hana.student@wsu.edu.et` | Student | Reporting, feedback |
| `dawit.student@wsu.edu.et` | Student | Cross-student access denial |

### Week 5 acceptance tracker — 14/14

This tracker covers the technician slice only. It stops at `PendingVerification`;
Week 6 has since completed both the admin verification slice and student feedback in the
trackers below. Notifications, FCM, deep links and offline retry are still later slices.
Current verification:
`dotnet test` 112 unit + 14 integration,
`flutter analyze`, `flutter test`, `npm run build`, `npm run lint`, plus the
`week5_workupdates_smoke.ps1`, `week5_workflow_smoke.ps1` and
`week5_task_order_smoke.ps1` API smokes.

| # | Week 5 check | Status | Evidence |
|---|---|---|---|
| 1 | Technician login lands on My Tasks; student on Home; Admin gets the web-dashboard notice | done | `technician_models_test.dart`, `router.dart`, `app_shell.dart` |
| 2 | Technician sees assigned reports only; other technician gets `404`, student `403` | done | workflow/work-update smokes, permission handlers |
| 3 | Task list ordered overdue first, then earliest due date, priority, stable id; no deadline last | done | `TechnicianTaskOrderTests.cs`, `week5_task_order_smoke.ps1` |
| 4 | Active list and work history support pull-to-refresh and keep a stable total across pages | done | `TasksScreen` `RefreshIndicator`, `assignments/my` smoke |
| 5 | Task detail shows problem, location, photos, embedded history and works without a contact call | done | shared `ReportDetailScreen` with `GET /reports/{id}` |
| 6 | Accept moves `Assigned → InProgress` and sets `accepted_at` | done | workflow smoke |
| 7 | Internal notes take the author from the bearer token and never change `rowVersion` | done | work-update smoke, `CreateWorkUpdateHandler` |
| 8 | Time logs accept only 1–1440 minutes; invalid values return `422` and do not write | done | work-update smoke, `LogWorkTimeHandler` |
| 9 | Hold requires a reason, writes history plus a `Hold` work log, and blocks submit while held | done | workflow smoke, `ChangeReportStatusHandler` |
| 10 | Resume requires a reason and writes a `Resume` work log before work continues | done | workflow smoke |
| 11 | Completion evidence is uploaded as `Completion` by the current technician for that report | done | workflow smoke, `uploadCompletionImage` |
| 12 | Foreign evidence and no evidence are rejected with `422 validation_failed` | done | `EvidenceRulesTests.cs`, workflow smoke |
| 13 | Submit ends at `PendingVerification`; technicians cannot resolve; stale `rowVersion` is `409 stale_row` | done | workflow smoke, `StatusMachineTests` in `DomainTests.cs` |
| 14 | Student reporting/admin queue remain unchanged and completed work appears in technician history | done | `week5_task_order_smoke.ps1`, `assignments/my?status=history` smoke |

### Week 6 Slice 1 acceptance tracker — 9/9

Admin verification queue and decision flow only. No migration was required: statuses,
`resolved_at`, `report_history` and queue indexes already exist in `db/schema.sql`.
Verification: `dotnet test` **112 unit + 14 integration**, `npm run lint`,
`npm run build`, and `scripts/week6_verification_smoke.ps1` (all checks passed).

| # | Week 6 Slice 1 check | Status | Evidence |
|---|---|---|---|
| 1 | Admin sees only `PendingVerification` reports with details, photos, history, work notes and `rowVersion` | done | verification smoke, `VerificationQueuePage.tsx`, `VerificationDetailPage.tsx` |
| 2 | Technician and student cannot access the queue (`403`) | done | verification smoke, `GetVerificationQueueHandler` |
| 3 | Admin resolves a pending report; `resolvedAt`/`closedAt` set | done | verification smoke, `VerificationDecisionHandler` |
| 4 | Admin returns to `InProgress` with a reason | done | verification smoke, history probe |
| 5 | Blank or whitespace-only return reason is `422 validation_failed` (`note`) | done | verification smoke, `VerificationRuleTests.cs` |
| 6 | Stale `rowVersion` is `409 stale_row` with no write | done | verification smoke, `WorkflowGuard` |
| 7 | Both decisions append correct `report_history` rows with the acting admin and return reason | done | verification smoke SQL probes, timeline assertion |
| 8 | Other statuses cannot be decided through the aliases (`409 invalid_transition`) | done | verification smoke, `VerificationRules.IsAwaitingVerification` |
| 9 | Student and technician workflow permissions are unchanged | done | verification smoke, `VerificationRuleTests.cs`, `WorkflowRuleTests.cs` |

The dedicated smoke creates its own report, drives it to `PendingVerification`, checks
every case above, then deletes only that report and its media.

### Approved fix → student feedback loop — 7/7

The technician's completion photo, the admin's approval and the reporter's answer are
the existing `submit`, `resolve` and `feedback` endpoints; no new table or workflow
engine was added. `hasFeedback` on the report list DTO lets the mobile home hide the
prompt once the reporter has answered.

Verification: `dotnet test` **112 unit + 14 integration**, `flutter analyze` (clean),
`flutter test` **12 tests**, `npm run lint`/`npm run build`, and the extended
`scripts/week6_verification_smoke.ps1` (all checks passed). The mobile web app was also loaded
in Chrome via CDP: the login screen renders, with no JS exceptions and no startup-error
notice.

| # | Check | Status | Evidence |
|---|---|---|---|
| 1 | Technician uploads a completion photo and sends the fix to the admin queue | done | verification smoke, `task_actions.dart` |
| 2 | Admin reviews the photo and approves the fix | done | verification smoke, `VerificationDetailPage.tsx` |
| 3 | Feedback before approval is `422 validation_failed` | done | verification smoke |
| 4 | After approval the reporter submits a 1–5 rating and optional comment | done | verification smoke, `_FeedbackCard` |
| 5 | A second answer is `409 feedback_exists`; another role gets `403` | done | verification smoke, `SubmitFeedbackHandler` |
| 6 | `hasFeedback = true` in the list clears the student home prompt | done | verification smoke, `feedbackPendingProvider` |
| 7 | Blank mobile page fixed; startup failure now shows a recovery message | done | fresh `-d web-server` run, CDP DOM/console check, `web/index.html` |

## 5.3 Golden path — the acceptance script

This is the release gate. Run it on staging, with three physical devices and a printed
QR label, before every demo and before go-live. Any failure blocks the release.

| # | Actor | Action | Expected result |
|---|---|---|---|
| 1 | — | Fresh database, `schema.sql` + `seed.sql` applied | `select count(*) from reports` = 6; API healthy |
| 2 | Student (phone) | Log in as `hana.student@wsu.edu.et` | Home shows 3 total, 2 open, 1 resolved |
| 3 | Student | Tap Scan, scan the printed `UF-B204-X7K92` label | Facility card: Block B · Room 204 · Classroom, with category list |
| 4 | Student | Submit "Projector does not turn on", category IT, priority High, one photo | `201`; reference `WSU-2026-00000N`; status `Submitted`; `dueAt` = submitted + 24 h (High cap) |
| 5 | Student | Open My Reports | New report at top, status chip "Submitted", photo thumbnail loads |
| 6 | Admin (web) | Open Dashboard, refresh | Submitted count +1; new row in recent submissions with correct room and reference |
| 7 | Admin | Open the report | Photo, description, reporter name, timeline with one entry, `rowVersion` present |
| 8 | Admin | Assign IT Services → Yohannes, priority High, note | Status `Assigned`; assignment active; history gains `Submitted → UnderReview → Assigned`; technician notified |
| 9 | Technician (phone) | Log in as `yohannes.tech@wsu.edu.et` | Task at top of list (overdue first), badge shows 1 unread |
| 10 | Technician | Open task, Accept | Status `InProgress`; `accepted_at` set; student timeline shows "Work started" |
| 11 | Technician | Add note "Replaced HDMI switcher", upload completion photo, Submit for verification | Status `PendingVerification`; evidence media attached; admin verification queue shows it |
| 12 | Technician | Attempt to set status to `Resolved` via API | `403 forbidden` (separation of duties holds) |
| 13 | Admin | Verification queue → open → Resolve | Status `Resolved`; `resolved_at` and `closed_at` set; `report_history` has 6 rows for this report |
| 14 | Student | Open notification / report | Status "Resolved"; timeline complete; feedback form visible |
| 15 | Student | Submit 5 stars + comment | `201`; feedback appears on the report; analytics satisfaction count +1 |
| 16 | Admin | Analytics overview for today | Resolved +1; resolution time matches `resolved_at − submitted_at`; SLA compliance reflects it |
| 17 | Admin | Open report history | Every transition with actor, timestamp, note; no gaps |
| 18 | Student (second account) | Request the first student's report by ID | `404 not_found` — not 403, no existence leak |
| 19 | Admin (second tenant) | Request the WSU report by ID | `404 not_found` |
| 20 | Admin | Revoke the B-204 QR, then scan it | Scanner shows "This code has been replaced" (`410`), not a crash |
| 21 | Admin (web) | Facilities → Room 204 → rotate, type the room code, download A6 label | New token shown once; PDF prints as one A6 landscape page with room name and short code |
| 22 | Student (phone) | Scan the newly printed label | Facility card: Block B · Room 204 |
| 23 | Admin | Rotate the same code twice in rapid succession via two tabs | One `200`, one `409 qr_rotation_conflict`; exactly one active code remains |
| 24 | Student | Make 31 rapid scans from one device | 31st shows "Too many attempts" (`429`, `Retry-After: 60`) |
| 25 | Student | Start a report, leave the form, reopen it on the same device | Text, category, room and photos are restored; the same idempotency key is reused |
| 26 | Student | Choose a room/category that already has an open report | Inline warning with the reference number; submit stays enabled |
| 27 | Student | Submit from manual entry with one photo and a fresh key | `201`, `reportedVia: Manual`, photo loads in detail and in the admin queue |
| 28 | Student | Scan a label and submit with one photo | `201`, `reportedVia: Qr`, correct room, category and `dueAt` |
| 29 | Student | Replay the last submission with the same key | Same `201`, same report id; a changed body gives `409 duplicate_idempotency_key` |
| 30 | Anonymous | Open the signed photo URL from the detail response, then alter one character | Original loads (`200`, `image/jpeg`); altered URL returns `403` |

**Pass criterion:** steps 1–30 pass in one run, with no database edits, step 13's
history count is exactly what the transition table predicts, and steps 20–24 prove the
print → scan → revoke → replaced → rotate → scan-new loop on a real device.

## 5.4 Permission tests

Automated, one test per row per role. Expected results:

| Endpoint | Student | Technician | Admin | SuperAdmin |
|---|---|---|---|---|
| `POST /reports` | 201 | 403 | 403 | 403 |
| `GET /reports` | 200 (own only) | 200 (assigned only) | 200 (tenant) | 403 |
| `GET /reports/{otherStudentReport}` | 404 | 404 | 200 | 404 |
| `PATCH /reports/{id}/status → Resolved` | 403 | 403 | 200 (from PendingVerification) | 403 |
| `PATCH /reports/{id}/status → InProgress` | 403 | 200 (own assignment) | 403 | 403 |
| `POST /reports/{id}/assign` | 403 | 403 | 200 | 403 |
| `POST /locations/{id}/qr` | 403 | 403 | 200 | 403 |
| `GET /analytics/overview` | 403 | 403 | 200 | 403 |
| `POST /users` | 403 | 403 | 201 | 403 |
| `POST /admin/universities` | 403 | 403 | 403 | 201 |
| `GET /media/{id}` for a report you cannot see | 404 | 404 | 200 | 404 |

Two additional rules tested explicitly:

- **Technician sees only assigned work.** Create two technicians and two reports;
  technician A lists tasks and must see exactly one.
- **A deactivated user's token stops working** within the access-token lifetime, and
  their refresh token is rejected immediately.

## 5.5 Tenancy tests

For each list and detail endpoint, with two universities seeded:

1. List as tenant A returns zero rows from tenant B (`total` is correct, not just
   filtered client-side).
2. Detail by ID from tenant B returns `404`.
3. Creating a report with a `locationId` from tenant B returns `422` (composite FK or
   validation), never a row.
4. Assigning a technician from tenant B returns `422`.
5. Analytics for tenant A never includes tenant B rows — asserted on totals, not just
   the array.
6. A SuperAdmin token gets `403` on every report endpoint.

Also a database-level test: attempt a raw insert of a report whose `location_id`
belongs to another university and assert the composite FK rejects it.

## 5.6 QR tests

| Case | Expected |
|---|---|
| Valid active token | 200 with facility and categories |
| Unknown token | 404 `qr_not_found`, generic body |
| Revoked token | 410 `qr_revoked` |
| Token of a deactivated location | 403 `facility_inactive` |
| Rotate twice in parallel | Exactly one active code; the loser gets `409 qr_rotation_conflict` |
| Revoked token in a report submission | 422 `location_mismatch` if it disagrees with `locationId` |
| Malformed token (`UF-`, 200 chars, SQLi string) | 404, no 500, no delay difference > 50 ms |
| 31 lookups in a minute from one IP | 429 `rate_limited` with `Retry-After: 60` |
| Download label for a rotated code | `%PDF` magic bytes, A6 MediaBox `420 × 298`, room name and short code present |
| Download label for a seeded (pre-label) code | 404 `label_not_found` until rotated |
| Student / technician / SuperAdmin calling QR CRUD | 403; only Admin may generate, rotate, revoke or download |

Unit coverage lives in `QrRuleTests` (token normalisation, hashing, hint length) and
DB-level guarantees in `QrInvariantTests` (partial unique index, revoked-code check
constraint, `label_pdf` column installed by migration 002). Both run against the real
seeded PostgreSQL, never an in-memory provider.

## 5.7 Concurrency, idempotency and data integrity

| Test | Expected |
|---|---|
| Two admins resolve the same report simultaneously | One 200, one 409 `stale_row`; exactly one `Resolved` history row |
| Same `Idempotency-Key` + same body, sent twice | One report created, both responses 201 with the same `id` |
| Same key + different body | 409 `duplicate_idempotency_key` |
| Two active assignments for one report (raw insert) | Partial unique index rejects |
| Two active QR codes for one location (raw insert) | Partial unique index rejects |
| `UPDATE report_history SET note = 'x'` | Trigger raises exception |
| Delete a user who reported a report | Rejected by FK; user must be soft-deleted |
| Report `Resolved` without `resolved_at` | Check constraint rejects |
| Report `Rejected` without reason | Check constraint rejects |
| Report with 4 001-character description | 422 validation error |

### Media and duplicate-hint cases (Week 3)

| Case | Expected |
|---|---|
| Upload a text file renamed `.png` | `415 unsupported_media_type` (magic bytes, not the filename) |
| Upload a 2400 × 1200 PNG | Stored as JPEG ≤ 1600 px on the long edge |
| Upload a 32 × 16 PNG | Stays 32 × 16 — no upscaling |
| Upload an image over 40 MP | `413 upload_too_large` |
| Upload a sixth photo to one report | `422 too_many_images` |
| Upload to a `Resolved` report | `409 report_closed` |
| `GET /media/{id}` with a token that cannot see the report | `404`, not 403 |
| `GET /media/{id}/content` with no `sig` or an expired one | `403` |
| Signed URL used as another media id | `403` — the HMAC is bound to one id |
| Duplicate hint before the first report at a room/category | `hasOpenReport: false` |
| Duplicate hint after submitting | `hasOpenReport: true`, correct reference number |
| Duplicate hint for another student's report | `hasOpenReport: false` — role-scoped visibility |
| Reopened report | Counts as open in the hint and the mobile Open filter |

`MediaPipelineTests` covers the signing, magic-byte sniffing, downscale-only rule and
the migration-003 index against the real database. Draft JSON round-tripping is
covered by `mobile/test/report_draft_test.dart`.

### Administration cases (Week 4)

| Test | Expected |
|---|---|
| Admin triages a new report and assigns IT + technician | Status `Assigned`; technician detail and `GET /reports` both show the report |
| Admin then tries to assign a technician from another department | `422 validation_failed`; message names department membership; no new assignment row |
| Assignment attempted before triage (`Submitted`) | `409 invalid_transition`; web button is disabled with “Start reviewing this report first” |
| Assignment panel lists technicians | Only active technicians with the selected `departmentId`; changing department resets the choice |
| Admin creates/updates a technician with a department | `departmentId` is required for Technicians, must be active in the same tenant, and is returned by `GET /users` |
| Assignment from `InProgress` without returning to `UnderReview` | `409 invalid_transition`; no new assignment row |
| Assign with a priority override but no note | `422 validation_failed`; `dueAt` unchanged |
| Assign with a valid override | Priority/SLA updated; history note contains old → new priority and reason |
| Technician tries to resolve | `403 forbidden` (separation of duties) |
| Reporter tries to reopen after 15 days | `403 forbidden` |
| Non-reporter calls `/withdraw` | `403 forbidden` |
| Admin rejects with no reason | `422 validation_failed` |
| Any mutation without `rowVersion` | `422 validation_failed` naming `rowVersion` |
| Two admins resolve the same report with the same `rowVersion` | One `200`, one `409 stale_row`; exactly one `Resolved` history row |
| Queue: filter by status set, category, priority, overdue and text | Each result matches all active filters; total counts the full filtered set |
| Queue: page through reports that share `submittedAt` | Composite cursor includes no gaps or duplicates |
| Admin changes filters then copies the URL | Reload restores status, building, category, priority, search and overdue |
| Dashboard as Admin | KPI values come from `GET /analytics/overview` |
| Dashboard as technician/student | Counts are scoped to visible reports; no overview call |

`WorkflowRuleTests` pins the complete transition table, composite cursor encoding and
`rowVersion` token rules, so an accidental new edge fails the build before it reaches
an admin. The live smoke scripts exercise the golden path (submit → triage → assign →
technician starts → completion photo → verification → concurrent resolve conflict),
priority/reject/withdraw guards, every queue filter and composite pagination. They
assert a single `Resolved` history row, check `/analytics/overview`, and remove their
own reports and temporary second admin afterwards. The assignment smoke script checks
department counts (three technicians per department), the `Submitted` guard,
mismatched technician/department rejection, successful assignment, technician
visibility, and technician create/update with department. Migration 004 adds the
missing implicit `text → notification_type` cast used when assignment writes a
notification; migration 005 adds technician department membership and the extra seeded
technicians.

## 5.8 Performance targets

Measured on staging with seeded data scaled to ~5 000 reports and ~500 facilities.

| Operation | Target (p95) |
|---|---|
| `GET /reports?limit=25` (admin, filtered) | < 300 ms |
| `GET /reports/{id}` with timeline + media | < 250 ms |
| `POST /reports` including image metadata | < 400 ms |
| `GET /assignments/my` | < 200 ms |
| `GET /analytics/overview` (30-day range) | < 800 ms |
| QR lookup | < 100 ms |
| Image upload (3 MB) end to end | < 3 s |

If analytics exceeds the target, add a materialised daily aggregate; do not add a cache
in front of a query you have not measured.

## 5.9 Pilot rollout

**Scope:** one university, four buildings (Block A, Block B, Main Library, Dormitory 1),
ten labelled facilities, five departments, fifteen technicians (three per department),
~20 students.

### Timeline

| When | Activity |
|---|---|
| T-14 days | Real building/room data loaded; labels printed and laminated |
| T-10 | Admin training (2 people, 60 min): triage, assign, verify, rotate a QR |
| T-7 | Technician training (3 people, 45 min): accept, note, photo, submit |
| T-5 | Student session (20 people, 30 min): scan, report, track |
| T-3 | Dry run of the golden path on site, on campus wifi, on real phones |
| T-0 | Soft launch: QR labels live, reporting open, daily check-in for one week |
| T+7 | First review with the facilities manager; fix top three friction points |
| T+30 | Pilot report: metrics below, decision on wider rollout |

### Communication

- One A5 poster per pilot building: "Something broken? Scan this." with a QR to the
  app download and a photo of a hand scanning a door label.
- One page per role (student / technician / admin) with five screenshots and three
  sentences. Printed, not emailed.
- A single WhatsApp/Telegram group for pilot users and the developer on call, week 1.

### Support

- Named on-call developer for the pilot month; response within 4 working hours.
- Runbook for: rotate a QR, reset a password, reassign a stuck report, resolve a report
  that cannot move forward, restore from backup.
- A visible "Report a problem with UniFix" email for the app itself.

## 5.10 Success metrics

Measured weekly from the dashboard and one SQL export. Targets are for **week 4** of
the pilot, not day 1.

| Metric | Target | Why it matters |
|---|---|---|
| Reports submitted | ≥ 60 in 4 weeks | Proves the channel is used, not just installed |
| QR adoption | ≥ 60% of reports | The core hypothesis of the product |
| Median first response | < 4 hours | The student must see that someone acted |
| Median resolution (High) | < 24 hours | Matches the SLA the system promises |
| Median resolution (Normal) | < 72 hours | — |
| SLA compliance | ≥ 80% | Realistic for a first pilot |
| Reopen rate | < 10% | Quality of repairs, not speed |
| Student satisfaction | ≥ 4.0 / 5 (n ≥ 30) | Usefulness, not novelty |
| Overdue backlog at week 4 | < 10 reports | The queue is under control |
| Cross-tenant or permission incidents | 0 | Non-negotiable |

If QR adoption is below 40% by week 4, the problem is placement or signage, not the
software — walk the buildings and look at where the labels actually are.

## 5.11 Go / no-go checklist

- [ ] Golden path passes on staging and on site
- [ ] Permission matrix and tenancy suites green in CI
- [ ] QR labels printed for all pilot facilities; rotation tested on a real label
- [ ] Backups configured and one restore rehearsed
- [ ] Admin, technician and student accounts created; passwords distributed securely
- [ ] On-call developer and escalation contact agreed in writing
- [ ] Runbook printed and handed to the facilities manager
- [ ] Metrics export works and someone owns reading it weekly
- [ ] Known-issues list published (not hidden) to pilot users
