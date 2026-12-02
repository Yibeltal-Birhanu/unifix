# 2. Domain model

The database is the contract. `db/schema.sql` is executable and authoritative; this
document explains the reasoning and the rules the schema cannot express by itself.

## 2.1 Entity relationship diagram

```mermaid
erDiagram
  UNIVERSITIES ||--o{ USERS : "employs / enrols"
  UNIVERSITIES ||--o{ DEPARTMENTS : owns
  UNIVERSITIES ||--o{ BUILDINGS : owns
  UNIVERSITIES ||--o{ CATEGORIES : owns
  UNIVERSITIES ||--o{ REPORTS : owns

  BUILDINGS ||--o{ LOCATIONS : contains
  LOCATIONS ||--o{ LOCATIONS : "parent of"
  LOCATIONS ||--o{ FACILITY_QR_CODES : "identified by"
  LOCATIONS ||--o{ REPORTS : "is reported at"

  USERS ||--o{ USER_ROLES : has
  ROLES ||--o{ USER_ROLES : grants
  USERS ||--o{ REPORTS : submits
  USERS ||--o{ REFRESH_TOKENS : holds

  CATEGORIES ||--o{ REPORTS : classifies
  CATEGORIES ||--o{ CATEGORY_DEPARTMENTS : "routed to"
  DEPARTMENTS ||--o{ CATEGORY_DEPARTMENTS : handles

  REPORTS ||--o{ ASSIGNMENTS : "worked through"
  REPORTS ||--o{ WORK_UPDATES : "progress log"
  REPORTS ||--o{ REPORT_HISTORY : "status trail"
  REPORTS ||--o{ REPORT_MEDIA : "evidence"
  REPORTS ||--o| FEEDBACK : "rated by"
  ASSIGNMENTS ||--o{ WORK_UPDATES : records
  DEPARTMENTS ||--o{ ASSIGNMENTS : owns
  USERS ||--o{ ASSIGNMENTS : "assigned to"

  USERS ||--o{ NOTIFICATIONS : receives
  REPORTS ||--o{ NOTIFICATIONS : "triggers"
```

## 2.2 Entity catalogue

| Entity | Purpose | Key rules |
|---|---|---|
| `universities` | Tenant root | `code` is uppercase, 2–8 chars, used in report references |
| `university_counters` | Per-tenant sequences | Atomic via `INSERT … ON CONFLICT DO UPDATE … RETURNING` |
| `users` | All people, one table | Soft delete only; `password_hash = '!'` means locked; SuperAdmin has null tenant; technicians have `department_id` |
| `roles` / `user_roles` | RBAC | A user may hold more than one role (e.g. admin + technician) |
| `refresh_tokens` | Session state | Hashed; rotation chain via `replaced_by` |
| `departments` | Maintenance units | Code unique per tenant; `users(department_id, university_id)` references `(id, university_id)` |
| `buildings` | Physical blocks | Code unique per tenant |
| `locations` | Rooms and facilities, one tree | Parent must share `building_id`; `code` unique per building |
| `facility_qr_codes` | Printed identifiers | One active per location; hash only; revocable |
| `categories` | Problem taxonomy | Per tenant; carries default priority and SLA hours |
| `category_departments` | Routing table | At most one default department per category |
| `reports` | The work item | Reference unique per tenant; status machine below |
| `assignments` | Who is working on it | At most one active per report |
| `work_updates` | Notes, time logs, status changes, hold/resume | Internal by default; Week 5 exposes them only to the assigned technician and Admin |
| `report_media` | Photo metadata | Max 10 MB, jpeg/png/webp, key not path |
| `report_history` | Immutable status trail | Append-only trigger; every transition writes one row |
| `notifications` | In-app inbox | Per user; `payload` holds deep-link data |
| `notification_outbox` | Delivery queue | Retry/backoff; per channel |
| `feedback` | Satisfaction | One per report, only after `Resolved` |

## 2.3 Invariants

These are enforced in code and, where possible, in the database. Each is a test.

| ID | Invariant | Enforced by |
|---|---|---|
| INV-01 | Every tenant-owned row has a `university_id` matching its parent | Composite FKs |
| INV-02 | A report's reporter, location and category belong to the same university | Composite FKs on `reports` |
| INV-03 | A report reference is unique per university | `ux_reports_reference` |
| INV-04 | A report always has exactly one current status | `status not null` + transition handler |
| INV-05 | Only legal transitions are written; every status, assignment, priority or withdrawal write adds one `report_history` row | Workflow handlers + tests |
| INV-06 | `report_history` cannot be updated or deleted | `trg_report_history_append_only` |
| INV-07 | A report has at most one active assignment | `ux_assignments_one_active` |
| INV-08 | A location has at most one active QR code | `ux_qr_one_active_per_location` |
| INV-09 | A revoked QR code has `revoked_at`; an active one does not | `ck_qr_revoked_consistency` |
| INV-10 | `Rejected` requires a reason; `OnHold` requires a reason | Check constraints |
| INV-11 | `Resolved` requires `resolved_at` | `ck_reports_resolved_at` |
| INV-12 | A technician can only act on the report they are actively assigned to | Handler guard + policy |
| INV-13 | A technician cannot move a report to `Resolved` | Transition table |
| INV-14 | Feedback exists only for a resolved report, once | Handler guard + unique index |
| INV-15 | A parent location is in the same building | Composite FK `(parent_location_id, building_id)` |
| INV-16 | Deleting a user never deletes their reports | `on delete restrict` + soft delete |
| INV-17 | Concurrent admin edits cannot silently overwrite each other | Required `rowVersion` on every mutation, checked before write and in the conditional `UPDATE` (prototype: microsecond `updated_at`; production target: `xmin`) → `409 stale_row` |
| INV-18 | A technician is assigned only to reports in their own department | Composite FK `(department_id, university_id)` + assignment handler; mismatch → `422 validation_failed` |

## 2.4 Status machine

Ten states. Every edge below is the complete set; anything else returns
`409 Conflict` with code `invalid_transition`.

| From | To | Actor | Guard / side effect |
|---|---|---|---|
| `Submitted` | `UnderReview` | Admin | Sets `first_response_at` |
| `Submitted` | `Rejected` | Admin | Reason required |
| `Submitted` | `Withdrawn` | Reporter | Own report |
| `UnderReview` | `Assigned` | Admin | Assignment endpoint only; `Submitted` must be triaged here first; creates active assignment, notifies technician |
| `UnderReview` | `Rejected` | Admin | Reason required |
| `UnderReview` | `Withdrawn` | Reporter | Own report |
| `Assigned` | `InProgress` | Assigned technician | `accepted_at` set |
| `Assigned` | `UnderReview` | Admin | Ends assignment (`end_reason = 'Unassigned'`); clears assignee and department |
| `Assigned` | `OnHold` | Admin, assigned technician | Reason required |
| `Assigned` | `Rejected` | Admin | Reason required; ends assignment |
| `InProgress` | `PendingVerification` | Assigned technician | Completion evidence required |
| `InProgress` | `OnHold` | Admin, assigned technician | Reason required |
| `InProgress` | `UnderReview` | Admin | Reassignment preparation; ends assignment |
| `PendingVerification` | `Resolved` | Admin | Admin role required; sets `resolved_at`, `closed_at` |
| `PendingVerification` | `InProgress` | Admin | Verification failed; reason required |
| `PendingVerification` | `OnHold` | Admin | Reason required |
| `OnHold` | `InProgress` | Admin, assigned technician | Reason required; clears hold reason |
| `OnHold` | `Assigned` | Admin | Reassign; ends old assignment |
| `OnHold` | `Rejected` | Admin | Reason required |
| `Resolved` | `Reopened` | Reporter (≤ 14 days), Admin | Reason required; `reopened_count += 1` |
| `Reopened` | `UnderReview` | Admin | Clears resolution/closed timestamps |

The `/reports/{id}/resolve` and `/reports/{id}/return-to-work` shortcuts are decision
aliases, not extra edges: they require the Admin role and a `PendingVerification` report,
then delegate to the same status handler. A blank return reason is rejected before the
write; a changed row is `409 stale_row`. The admin queue is the same role-scoped report
query with status forced to `PendingVerification`; no separate verification table is
introduced.

Hold and resume reasons are written to `report_history` for the public timeline and to
`work_updates` as internal `Hold` / `Resume` entries for the technician work log.
Completion evidence is validated as a `Completion` media row uploaded by the acting
technician for the same report; foreign ids are rejected.
| `Reopened` | `Assigned` | Admin | Assignment endpoint only; direct re-assign allowed |
| `Rejected` | `Reopened` | Admin | Reason required (mistaken rejection) |

`Assigned` is reached only through `POST /reports/{id}/assign`; `PATCH /status` rejects
`to: "Assigned"` so a department and technician are always chosen deliberately. From
`Assigned`, `OnHold`, `Reopened` or an existing `Assigned` reassignment the assignment
endpoint may be used. `InProgress` must first return to `UnderReview` for reassignment.
Every edge above requires a current `rowVersion`; a mismatch is `409 stale_row`.

Terminal: `Withdrawn`. `Resolved` is terminal except for reopening.

```mermaid
stateDiagram-v2
  [*] --> Submitted
  Submitted --> UnderReview
  Submitted --> Rejected
  Submitted --> Withdrawn
  UnderReview --> Assigned
  UnderReview --> Rejected
  UnderReview --> Withdrawn
  Assigned --> InProgress
  Assigned --> OnHold
  Assigned --> UnderReview
  Assigned --> Rejected
  InProgress --> PendingVerification
  InProgress --> OnHold
  InProgress --> UnderReview
  PendingVerification --> Resolved
  PendingVerification --> InProgress
  PendingVerification --> OnHold
  OnHold --> InProgress
  OnHold --> Assigned
  OnHold --> Rejected
  Resolved --> Reopened
  Reopened --> UnderReview
  Reopened --> Assigned
  Rejected --> Reopened
  Withdrawn --> [*]
```

### Why these constraints

- **Technician cannot resolve.** Separation of duties: the person who did the work does
  not certify it. This is the single most important anti-fraud rule in the workflow.
- **`PendingVerification` is a real state**, not a flag. It appears in queues, has its
  own SLA clock, and can be rejected back to `InProgress` with a reason.
- **`Reopened` is a state.** A reopened report must be triaged again; it should not jump
  straight back to `Assigned` without an admin looking at why the fix failed.
- **No hard delete.** Cancellation is `Withdrawn`, invalidity is `Rejected`. Both keep
  the record and the audit trail.

## 2.5 Permission matrix

`✓` = allowed, `—` = denied, `own` = only rows they own or are assigned to,
`uni` = within their university.

| Action | Student | Technician | Admin | SuperAdmin |
|---|---|---|---|---|
| Register / log in | ✓ | ✓ (invited) | ✓ (invited) | ✓ |
| Submit report | ✓ | — | — | — |
| View own reports | own | — | — | — |
| View report detail | own | own assignments | uni | — |
| Withdraw own report | own, pre-work | — | — | — |
| Reopen own report | own, ≤ 14 d | — | uni, anytime | — |
| Submit feedback | own, resolved | — | — | — |
| View assigned tasks | — | own | uni | — |
| Accept / start task | — | own | — | — |
| Add work note | — | own assignment | uni | — |
| Upload completion evidence | — | own assignment | uni | — |
| Submit for verification | — | own assignment | — | — |
| Put on hold | — | own assignment | uni | — |
| List all reports | — | — | uni | — |
| Assign department / technician | — | — | uni | — |
| Change priority | — | — | uni | — |
| Verify and resolve | — | — | uni | — |
| Reject report | — | — | uni | — |
| Manage buildings, locations, QR | — | — | uni | — |
| Manage departments and categories | — | — | uni | — |
| Manage users (create technician/admin) | — | — | uni | — |
| View analytics | — | limited: own workload | uni | — |
| Manage university settings | — | — | uni | — |
| Provision universities | — | — | — | ✓ |
| Read report content | — | — | uni | — (by design) |

Authorisation is implemented as named policies (`CanSubmitReport`, `CanVerifyReport`,
`CanManageFacilities`, …), each with a handler that checks role **and** row ownership.
Controllers declare the policy; handlers re-check the row. Two independent checks,
because a policy bug should not become a data breach.

## 2.6 Priority and SLA

`due_at` is computed at submission and recomputed when priority changes:

```
due_at = submitted_at + interval '1 hour' * least(category.sla_hours, priority_cap)
priority_cap: Urgent 4, High 24, Normal 72, Low 168
```

| Priority | Meaning | Examples |
|---|---|---|
| `Urgent` | Safety risk or total loss of a teaching space | Sparking socket, flooding, broken door lock on a lab |
| `High` | Space unusable for its purpose | No water, projector dead, no electricity |
| `Normal` | Degraded but usable | One dead light, slow wifi, dirty room |
| `Low` | Cosmetic or minor | Scratched desk, squeaky door |

Students pick from category defaults; admins may override on the report detail screen
or while assigning, and must give a reason. The override is recorded in
`report_history.note` and recalculates `due_at` immediately.

Overdue = `due_at < now()` and status not in (`Resolved`, `Rejected`, `Withdrawn`).
The admin queue can filter to overdue rows and marks them red; technician task lists
sort overdue first. Overdue is the only dashboard count shown in red.

## 2.7 Metric definitions

Fixed here so the dashboard, exports and the pilot report cannot disagree.

| Metric | Formula |
|---|---|
| Response time | `first_response_at − submitted_at` (median and p90, not just mean) |
| Resolution time | `resolved_at − submitted_at` |
| SLA compliance | resolved reports with `resolved_at ≤ due_at` ÷ resolved reports |
| Backlog | open reports (not terminal) |
| Overdue | open reports with `due_at < now()` |
| Reopen rate | reports with `reopened_count > 0` ÷ reports ever resolved |
| QR adoption | reports with `reported_via = 'Qr'` ÷ all reports |
| Department workload | active assignments per department |
| Satisfaction | mean `feedback.rating`, with response count |
| First-time-fix rate | resolved reports with `reopened_count = 0` ÷ resolved |

All dashboard numbers are filtered by `university_id` and by the selected date range,
using `submitted_at` for cohort metrics and `resolved_at` for outcome metrics. The
distinction is stated in the UI tooltip; mixing them is the most common analytics bug
in systems like this.

## 2.8 Report reference numbers

Format: `{UNIVERSITY_CODE}-{YEAR}-{6-digit sequence}`, e.g. `WSU-2026-000123`.

- Generated inside the insert transaction by `next_report_reference()`, so gaps are
  possible but duplicates are not.
- Sequence resets per calendar year (counter name `report:2026`).
- Immutable after creation.
- Displayed on every screen, notification and printed label, because it is what people
  say out loud.

## 2.9 Extension points

| Extension | Where it attaches | Migration impact |
|---|---|---|
| Asset-level tracking | `assets` table → `location_id`; `reports.asset_id` nullable | Additive |
| AI classification | `reports.ai_suggestion jsonb`, `reports.ai_confidence` | Additive |
| Department-level supervisors | New role `DepartmentManager` + `user_departments` | Additive |
| Multi-step approvals | `report_approvals` table keyed to `report_id` | Additive |
| Recurring problem detection | Query on `(location_id, category_id, resolved_at)`; no schema change | None |
| Public transparency dashboard | Read replica + aggregate views | None |
| Billing | `subscriptions` per university | Additive |

The rule: new capability is added by adding tables or nullable columns, never by
rewriting `reports`. That is what keeps an 8-week MVP from becoming an 8-month rewrite.
