# 3. API contract

Base URL: `https://<host>/api/v1`
Content type: `application/json` except image upload (`multipart/form-data`).

## 3.1 Conventions

| Concern | Rule |
|---|---|
| Versioning | Path segment `/v1`. Breaking change → `/v2`, never in place |
| Auth | `Authorization: Bearer <access token>` on everything except login, refresh, register, password reset, facility lookup |
| Timestamps | ISO 8601 UTC with `Z`, e.g. `2026-11-27T09:14:03Z` |
| IDs | UUID v4 as strings |
| Enums | Strings exactly as in the schema (`"UnderReview"`, `"Urgent"`) |
| Naming | `camelCase` JSON, plural resources |
| Nulls | Explicit `null`, never omitted — clients can rely on key presence |
| Errors | RFC 9457 `application/problem+json` with a stable `code` |
| Pagination | Cursor: `?limit=25&cursor=<opaque>` → `{ "items": [...], "nextCursor": "...", "total": 137 }` |
| Filtering | Query parameters; `status` and `priority` accept one value or a comma-separated set: `?status=Assigned,InProgress&buildingId=…&priority=High,Urgent` |
| Sorting | Report queues are fixed newest-first (`submitted_at desc, id desc`); no client-controlled `sort` in the MVP |
| Idempotency | `Idempotency-Key: <uuid>` on `POST /reports` (clients always send it; a replay returns the original result) |
| Concurrency | Every workflow mutation (status, assignment, priority, withdrawal) sends `rowVersion` (prototype: microsecond `updated_at` token; production target: Postgres `xmin`). Missing/malformed → `422 validation_failed`; mismatch → `409 stale_row` |
| Correlation | Every response carries `X-Trace-Id`; include it in bug reports |

### Error body

```json
{
  "type": "https://unifix.local/errors/invalid_transition",
  "title": "Invalid status transition",
  "status": 409,
  "code": "invalid_transition",
  "traceId": "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
  "errors": { "to": ["Allowed values: Resolved, InProgress, OnHold"] }
}
```

The human-readable message is in `title`; the MVP does not emit a separate `detail`
field. `errors` is present only for field-level validation failures. Clients should
show `title` and log `traceId`.

Stable `code` values: `validation_failed`, `unauthorized`, `forbidden`,
`not_found`, `invalid_transition`, `stale_row`, `duplicate_idempotency_key`,
`qr_revoked`, `qr_not_found`, `qr_rotation_conflict`, `facility_inactive`,
`rate_limited`, `upload_too_large`, `unsupported_media_type`, `too_many_images`,
`media_not_found`, `media_missing`, `report_closed`, `location_mismatch`,
`feedback_not_allowed`, `invalid_credentials`, `account_locked`, `email_taken`,
`code_taken`, `invalid_reset_token`, `invalid_password`, `registration_disabled`,
`building_not_found`, `location_not_found`, `location_inactive`, `parent_not_found`,
`label_not_found`, `report_not_found`, `technician_not_found`, `department_not_found`,
`priority_unchanged`, `server_error`, `bad_request`, `file_required`.

### Status codes

| Code | Used for |
|---|---|
| 200 | Read / update succeeded |
| 201 | Created (report, facility, image) — includes `Location` header |
| 202 | Accepted for async work (none in MVP) |
| 204 | Deleted / no content |
| 302 | Media redirect to signed URL |
| 400 | Malformed body |
| 401 | Missing/expired token |
| 403 | Authenticated but not allowed |
| 404 | Not found **or not in your tenant** (never distinguish) |
| 409 | Invalid transition, stale row, duplicate |
| 410 | Revoked QR token |
| 413 | Upload too large |
| 415 | Unsupported image type |
| 422 | Semantically invalid (e.g. feedback before resolution) |
| 423 | Account temporarily locked after repeated failed sign-ins |
| 429 | Rate limited, includes `Retry-After` |

## 3.2 Endpoint catalogue

Naming: admin management lives under `/locations`; `/facilities/{token}` is the
anonymous scan-resolution endpoint. Same physical rows, different resources.

### Auth and profile

| Method | Path | Who | Purpose |
|---|---|---|---|
| POST | `/auth/login` | anon | University ID or email + password → tokens |
| POST | `/auth/refresh` | anon (with refresh token) | Rotate session |
| POST | `/auth/logout` | any | Revoke current refresh token |
| POST | `/auth/register` | anon | Member self-sign-up → `202`, account created Pending |
| POST | `/auth/forgot-password` | anon | Create single-use reset token; always `200` |
| POST | `/auth/reset-password` | anon (with token) | Set new password; revokes sessions |
| GET | `/me` | any | Current user, roles, university |
| POST | `/me/password` | any | Change password (requires current); revokes sessions |

`PATCH /me` (name, phone, language) is planned for a later slice.

Self-sign-up is open to exactly three roles — `Student`, `Teacher` and
`CommunityWorker`; technicians and admins are provisioned by staff and are rejected
with `422`. Students and teachers must present a university ID (`UGR-<code>-<n>` /
`TEA-<code>-<n>`, matching their role and their university); community members have
no ID and must present the university's join code instead (`403 sign_up_closed`
when the university publishes none, `403 invalid_join_code` otherwise). Every
self-registered account is created `Pending` and receives **no tokens** — the
response is `202` with `{ "approvalStatus": "Pending", "message": "…" }`. Signing
in before approval answers `403 account_pending_approval`; a declined request
answers `403 account_rejected`. Only `POST /users/{id}/approve` (below) moves an
account to `Approved`.

### Facilities and QR

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/facilities/{token}` | anon, rate-limited | Validate QR, return facility + categories |
| GET | `/buildings?includeInactive=` | any | Picker data (scoped to tenant) |
| POST | `/buildings` | Admin | Create building |
| PATCH | `/buildings/{id}` | Admin | Rename / deactivate |
| GET | `/locations?buildingId=&includeInactive=&q=` | any | Room picker for manual reporting |
| GET | `/locations/{id}` | any | Single location (includes `hasActiveQr`) |
| POST | `/locations` | Admin | Create room / facility |
| PATCH | `/locations/{id}` | Admin | Rename / deactivate / reactivate |
| POST | `/locations/{id}/qr` | Admin | Rotate: revoke active, issue new (token returned once) |
| POST | `/locations/{id}/qr/revoke` | Admin | Revoke without replacement |
| GET | `/locations/{id}/qr/label.pdf` | Admin | Printable A6 label (stored at generation) |
| GET | `/locations/{id}/qr` | Admin | Current code metadata (never the token) |

`includeInactive=true` is Admin-only for management screens; other roles always
get active rows only. Creating a building or location with a duplicate code within
its scope returns `409 code_taken`; a parent from another building returns
`422`/`404 parent_not_found`.

### Reports

| Method | Path | Who | Purpose |
|---|---|---|---|
| POST | `/reports` | Student | Submit (idempotent) |
| GET | `/reports` | role-scoped | Student: own. Technician: assigned. Admin: tenant |
| GET | `/reports/verification` | Admin | Queue of `PendingVerification` reports; same list shape plus `rowVersion` |
| GET | `/reports/duplicate-hint` | role-scoped | Non-blocking warning: open report at this room + category |
| GET | `/reports/{id}` | role-scoped | Detail + media + assignment + embedded `timeline` |
| PATCH | `/reports/{id}/status` | per transition table | The single workflow endpoint (including reopen) |
| POST | `/reports/{id}/accept` | Assigned technician | Shortcut for `Assigned → InProgress` |
| POST | `/reports/{id}/hold` | Assigned technician | Shortcut for `InProgress → OnHold` with a reason |
| POST | `/reports/{id}/resume` | Assigned technician | Shortcut for `OnHold → InProgress` with a reason |
| POST | `/reports/{id}/submit` | Assigned technician | Shortcut for `InProgress → PendingVerification` with `Completion` evidence |
| POST | `/reports/{id}/resolve` | Admin | Shortcut for `PendingVerification → Resolved` |
| POST | `/reports/{id}/return-to-work` | Admin | Shortcut for `PendingVerification → InProgress`; reason required |
| PATCH | `/reports/{id}/priority` | Admin | Override priority with a required reason |
| POST | `/reports/{id}/assign` | Admin | Assign department + technician (also moves to `Assigned`) |
| GET | `/reports/{id}/work-updates` | Assigned technician, Admin | Internal note / time-log trail |
| POST | `/reports/{id}/work-updates` | Assigned technician | Add an internal work note |
| POST | `/reports/{id}/work-updates/time` | Assigned technician | Log 1–1440 minutes against the task |
| POST | `/reports/{id}/withdraw` | Student (own) | Cancel before work starts (also accepted via `/status`) |
| POST | `/reports/{id}/feedback` | Student (own, resolved) | Rating + comment |
| POST | `/reports/{id}/images` | Student (own), Technician (assigned) | Upload problem/completion photo |
| DELETE | `/reports/{id}/images/{mediaId}` | uploader or Admin | Remove before resolution |

`GET /reports` accepts `status=Submitted` or a comma-separated set such as
`status=Submitted,UnderReview,Assigned,InProgress,OnHold,PendingVerification,Reopened`
(the mobile "Open" filter), plus `priority=High,Urgent`, `overdueOnly=true`,
`buildingId`, `categoryId`, `locationId`, `assigneeId`, `from`, `to`, `q`, `cursor`
and `limit` (1–100, default 25). Admin and student results are newest-first with an
opaque `(submitted_at, id)` cursor. Technician results are ordered by overdue first,
then earliest due date (no deadline last), then higher priority, then a stable id
tie-breaker, with a matching opaque cursor. Treat the cursor as a token: its format is
role-specific and must not be reused across roles. The web queue writes these filters
into the URL so a view can be shared. Each list item also carries `hasFeedback`, which
tells the mobile client whether the reporter has already answered "Is the problem
solved?" for a resolved report.

`GET /reports/verification` is an Admin-only forced `status=PendingVerification` view
over the same query. It accepts `buildingId`, `categoryId`, `priority`, `q`, `cursor`
and `limit`, keeps the newest-first admin ordering and cursor, and returns the normal
report summary with `rowVersion` so a decision can be opened without a second request.
Technicians and students receive `403`. Completion photos and internal work notes are
loaded from `GET /reports/{id}` and `GET /reports/{id}/work-updates`.

`POST /reports/{id}/feedback` takes
`{ "rating": 1..5, "comment": "optional" }` and returns the updated report detail
with `feedback: { rating, comment, createdAt }`. Only the reporter may call it, only
after the admin approved the fix (`Resolved`), and only once: before resolution it is
`422 validation_failed`, other roles get `403`, and a second answer returns `409
feedback_exists`. Once it is stored, `hasFeedback` is true in `GET /reports`, so the
student home prompt disappears.

### Assignments (technician)

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/assignments/my?status=active|history` | Technician | Task list; `active` includes `Assigned`, `InProgress`, `OnHold` and `PendingVerification`, `history` is `Resolved` |

Task actions intentionally live on the report so there is only one workflow engine.
Use `POST /reports/{id}/accept`, `/hold`, `/resume` and `/submit`, plus
`GET|POST /reports/{id}/work-updates` for the internal trail. There are no
`/assignments/{id}` or `/assignments/{id}/...` action endpoints.

### Media

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/media/{id}` | anyone who can see the report | 302 → signed URL |
| GET | `/media/{id}/content?expires=&sig=` | anonymous (signed URL only) | Photo bytes |

### Administration

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/departments` | Admin | Active departments for the assignment panel |
| GET | `/categories` | any | Category picker (includes SLA defaults) |
| GET | `/users?approvalStatus=Pending` | Admin | Tenant-scoped accounts; the filter opens the join-request queue |
| POST | `/users` | Admin | Create Student / Teacher / CommunityWorker / Technician / Admin; technicians require `departmentId` |
| PATCH | `/users/{id}` | Admin | Name, phone, active, roles, `departmentId`, `newPassword` |
| POST | `/users/{id}/approve` | Admin | Approve a Pending sign-up (`409 not_pending` otherwise) |
| POST | `/users/{id}/reject` | Admin | Decline a Pending sign-up (`409 not_pending` otherwise) |
| GET | `/analytics/overview` | Admin | Dashboard KPI cards and 7-day trend |

### Notifications (in-app inbox)

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/notifications?cursor=&limit=` | any | Own inbox, newest first, cursor paginated |
| GET | `/notifications/unread-count` | any | Badge count for the alerts tab |
| POST | `/notifications/{id}/read` | any | Mark one; returns the remaining unread count |
| POST | `/notifications/read-all` | any | Mark the whole inbox read; returns `0` |

Rows are always scoped to the signed-in user: a notification id belonging to someone
else returns `404`, never `403`, so ids cannot be probed across accounts. Items carry
`reportId`/`reportReference` when they reference a report, so tapping one can deep-link
into the detail screen. An invalid `cursor` is ignored and page one is returned rather
than erroring.

Workflow triggers (actor never notifies themselves): new submission → all admins
(`ReportSubmitted`); assignment → technician (`ReportAssigned`, existing); resolve →
reporter (`ReportResolved`); reject → reporter (`ReportRejected`); verification
return-to-work → assigned technician (`StatusChanged`); student reopen of a resolved
report → all admins for re-triage (`StatusChanged`); supervisor reopen of a rejected
report → reporter (`StatusChanged`). Email/Push delivery through `notification_outbox`
remains future work — FCM and SMTP are out of this slice.

SuperAdmin provisions tenants but cannot read report content or department/user lists
for a tenant. Department/category CRUD screens remain placeholders in this slice; the
seeded catalogue is used by the assignment panel.

### Platform

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/universities` | SuperAdmin | List tenants |
| POST | `/universities` | SuperAdmin | Provision an empty tenant |
| PATCH | `/admin/universities/{id}` | SuperAdmin | Activate / deactivate (planned) |
| GET | `/health/live`, `/health/ready` | anon | Probes |

Admin can create and edit accounts only inside its own tenant; a supplied
`universityId` is ignored. SuperAdmin has no tenant and cannot read report content;
it must supply `universityId` when creating an account. `departmentId` must reference an
active department in the same university; it is required when `roles` contains
`Technician` and is returned on every user detail. Only technicians with a matching
`departmentId` may be assigned to that department's reports.

## 3.3 Core contracts

### POST `/auth/login`

```json
{ "email": "hana.student@wsu.edu.et", "password": "Passw0rd!" }
```

`200`

```json
{
  "accessToken": "eyJhbGciOiJIUzI1NiIs...",
  "expiresIn": 900,
  "refreshToken": "9f2c…",           // omitted for web clients using the cookie
  "user": {
    "id": "…0105",
    "fullName": "Hana Mulugeta",
    "email": "hana.student@wsu.edu.et",
    "roles": ["Student"],
    "university": { "id": "…0001", "name": "Wolaita Sodo University", "code": "WSU" }
  }
}
```

`401 invalid_credentials` for both wrong password and unknown email. `423` if locked.
`429` after 5 failures / 15 min.

### Identity administration (week 1)

`POST /auth/forgot-password` takes `{ "email": "…", "universityCode": "WSU" }`.
The university code is optional and only needed when one email exists at two tenants.
It always returns `200`, including for unknown emails, so accounts cannot be
enumerated. Delivery is out of band (email); the prototype has no mail provider, so
`Identity:ReturnResetTokenInResponse=false` by default and `Development` overrides it
to `true` for local testing. In that mode the response is `{ "token": "…" }`, which
is passed to `POST /auth/reset-password` as `{ "token": "…", "newPassword": "…" }`
(`204`). Tokens are single-use, expire after 60 minutes and are stored SHA-256 hashed.
A successful reset or password change revokes every refresh token for that user.

`POST /users` (Admin / SuperAdmin):

```json
{
  "fullName": "Selam Tesfaye",
  "email": "selam@wsu.edu.et",
  "password": "Passw0rd!",
  "roles": ["Technician"],
  "universityIdNumber": null,
  "phone": null,
  "universityId": null,
  "departmentId": "00000000-0000-0000-0000-000000000203"
}
```

Returns `200` with the created user:

```json
{
  "id": "…0110",
  "fullName": "Selam Tesfaye",
  "email": "selam@wsu.edu.et",
  "roles": ["Technician"],
  "isActive": true,
  "mustChangePassword": false,
  "failedLoginCount": 0,
  "lockedUntil": null,
  "lastLoginAt": null,
  "university": { "id": "…0001", "name": "Wolaita Sodo University", "code": "WSU" },
  "departmentId": "00000000-0000-0000-0000-000000000203",
  "universityIdNumber": null,
  "approvalStatus": "Approved",
  "approvedAt": null
}
```

`PATCH /users/{id}` accepts any subset of the same fields plus `isActive` and
`newPassword`. `departmentId` may be changed there as well; omit it (or send `null`)
to leave the current department unchanged. Deactivating a user or setting
`newPassword` revokes their sessions.
`SuperAdmin` cannot be granted through this endpoint. Duplicate emails give `409
email_taken`. Failed sign-ins increment `failedLoginCount`; after five failures the
account is locked for 15 minutes (`423 account_locked`), and clearing `lockedUntil`
via `PATCH /users/{id}` unlocks it immediately.

Approve and reject only act on an account whose `approvalStatus` is `Pending` and
that belongs to the caller's university (SuperAdmin may act across tenants);
anything else returns `404 user_not_found` or `409 not_pending`. Both record
`approvedBy` and `approvedAt`, and the updated user comes back with the new
`approvalStatus`.

`POST /universities` (SuperAdmin only):

```json
{ "name": "Bahir Dar University", "code": "BDU", "timezone": "Africa/Addis_Ababa" }
```

`201` returns `{ "id": "…", "name": "…", "code": "BDU", "timezone": "…",
"isActive": true, "createdAt": "…" }`. Codes are 2–8 uppercase letters and unique.

### GET `/facilities/{token}`

Anonymous. `200`:

```json
{
  "locationId": "…0404",
  "name": "Room 204",
  "code": "B-204",
  "type": "Room",
  "floor": "2",
  "building": { "id": "…0302", "name": "Block B", "code": "B" },
  "university": { "name": "Wolaita Sodo University", "code": "WSU" },
  "categories": [
    { "id": "…0603", "name": "IT and Equipment", "defaultPriority": "Normal" },
    { "id": "…0601", "name": "Electrical", "defaultPriority": "High" }
  ]
}
```

`404 qr_not_found` · `410 qr_revoked` · `403 facility_inactive` (location deactivated).

The response deliberately contains no tenant IDs, no report counts, no contact data.
It is rate-limited independently of authentication (see §3.4).

### QR lifecycle (week 2)

Token format: `UF-` + 20 Crockford base32 characters (alphabet excludes `I`, `L`,
`O`, `U`), rendered to humans as `UF-xxxxx-xxxxx-xxxxx-xxxxx` (100 bits of
entropy). Only `SHA-256(token)` is persisted in `facility_qr_codes.token_hash`;
the raw token is returned exactly once by `POST /locations/{id}/qr` and is never
stored. `token_hint` holds the **last five** characters for support lookups.

`POST /locations/{id}/qr` (Admin) returns:

```json
{
  "token": "UF-9YDVY-XGXZF-TNVTS-2JKQV",
  "qrUrl": "http://localhost:5173/f/UF-9YDVY-XGXZF-TNVTS-2JKQV",
  "qrCodeId": "…"
}
```

The same call revokes the previous active code, renders a fresh A6 landscape PDF
(QuestPDF + QRCoder, 420 × 298 pt) using `App:BaseUrl`, and stores it in
`facility_qr_codes.label_pdf`. That lets `GET /locations/{id}/qr/label.pdf` reprint
the label without knowing the token again. Seeded codes predate label storage and
return `404 label_not_found` until rotated.

`GET /locations/{id}/qr` returns metadata only — no token:

```json
{
  "qrCodeId": "…",
  "tokenHint": "2JKQV",
  "createdAt": "2026-11-28T13:19:44Z",
  "revokedAt": null,
  "revokeReason": null
}
```

Concurrency: one active code per location is enforced by the partial unique index
`ux_qr_one_active_per_location`. Within one API instance a per-location rotation
gate plus a monotonic version counter makes a simultaneous second rotation fail
with `409 qr_rotation_conflict` instead of issuing a code that is already stale;
across instances the unique index produces the same error. Deactivating a location
makes its token resolve to `403 facility_inactive`; revoking makes it `410
qr_revoked`.

### GET `/reports/duplicate-hint?locationId=&categoryId=`

Role-scoped with the same visibility rules as `GET /reports`: a student sees only their
own reports, a technician only assigned work. It is a warning, never a validation
error — the form stays submittable.

```json
{
  "hasOpenReport": true,
  "openCount": 1,
  "latestReferenceNumber": "WSU-2026-000124",
  "latestSubmittedAt": "2026-11-27T09:14:03Z"
}
```

"Open" means `Submitted`, `UnderReview`, `Assigned`, `InProgress`, `OnHold`,
`PendingVerification` or `Reopened`. Migration `003_week3_reporting.sql` adds the
partial index on `(university_id, location_id, category_id, submitted_at desc)` for
exactly that set.

### POST `/reports`

Headers: `Authorization`, `Idempotency-Key: 3f6c…`

```json
{
  "title": "Projector does not turn on",
  "categoryId": "00000000-0000-0000-0000-000000000603",
  "locationId": "00000000-0000-0000-0000-000000000404",
  "description": "The ceiling projector in Room 204 does not power on. Power LED stays red.",
  "priority": "High",
  "qrToken": "UF-B204-X7K92"
}
```

`201` with `Location: /api/v1/reports/{id}`

```json
{
  "id": "…0701",
  "referenceNumber": "WSU-2026-000124",
  "status": "Submitted",
  "priority": "High",
  "dueAt": "2026-11-28T09:14:03Z",
  "submittedAt": "2026-11-27T09:14:03Z",
  "location": { "id": "…0404", "name": "Room 204", "building": "Block B" },
  "category": { "id": "…0603", "name": "IT and Equipment" },
  "reportedVia": "Qr"
}
```

Rules:

- `reporterId` comes from the token. Sending one is ignored (not an error, just ignored).
- `locationId` and `qrToken` may both be sent; if the token resolves to a different
  location, the request is rejected `422 location_mismatch` — this catches a stale form.
- `priority` may be omitted; the category default applies.
- Replaying the same `Idempotency-Key` with the same body returns the original `201`
  response; with a different body returns `409 duplicate_idempotency_key`.
- `dueAt` is computed server-side (see `domain-model.md` §2.6).

### GET `/reports/{id}`

```json
{
  "id": "…0701",
  "referenceNumber": "WSU-2026-000124",
  "title": "Projector does not turn on",
  "description": "…",
  "status": "InProgress",
  "priority": "High",
  "reportedVia": "Qr",
  "rowVersion": "24815",
  "submittedAt": "2026-11-25T09:14:03Z",
  "firstResponseAt": "2026-11-25T09:49:03Z",
  "dueAt": "2026-11-26T09:14:03Z",
  "resolvedAt": null,
  "isOverdue": false,
  "location": {
    "id": "…0404", "name": "Room 204", "code": "B-204",
    "building": { "id": "…0302", "name": "Block B" }
  },
  "category": { "id": "…0603", "name": "IT and Equipment" },
  "reporter": { "id": "…0105", "fullName": "Hana Mulugeta" },
  "department": { "id": "…0203", "name": "IT Services" },
  "assignee": { "id": "…0104", "fullName": "Yohannes Tadesse" },
  "media": [
    { "id": "…", "kind": "Problem", "url": "/api/v1/media/…", "contentType": "image/jpeg", "width": 1600, "height": 1200, "uploadedByMe": true }
  ],
  "timeline": [
    { "at": "2026-11-25T09:14:03Z", "oldStatus": null, "newStatus": "Submitted", "by": "Hana Mulugeta", "note": "Reported via QR at B-204" },
    { "at": "2026-11-25T09:44:03Z", "oldStatus": "Submitted", "newStatus": "UnderReview", "by": "Selamawit Bekele", "note": null }
  ],
  "feedback": null
}
```

`timeline` is the ordered `report_history` trail (status changes, assignment, priority
override reason). It is the same shape for every authorised viewer; internal
`work_updates` are not exposed by this endpoint. Reasons entered by staff are visible
in the timeline, so write them as if the reporter will read them.

### PATCH `/reports/{id}/status`

The single status endpoint. The client never sets arbitrary fields. `status` is accepted
as a legacy alias for `to`.

```json
{
  "to": "PendingVerification",
  "note": "Replaced the HDMI switcher; tested with two laptops.",
  "rowVersion": "24815",
  "evidenceMediaIds": ["…"]
}
```

| Field | Required when |
|---|---|
| `to` | always (legacy `status` also accepted) |
| `note` | `Rejected`, `OnHold`, `OnHold → InProgress`, `Reopened`, `PendingVerification → InProgress` |
| `rowVersion` | always |
| `evidenceMediaIds` | optional for `PendingVerification`; every supplied id must be a `Completion` photo uploaded by this technician for this report |

If no ids are supplied, the server falls back to the technician's existing
`Completion` photos on that report. If no valid evidence exists, submission returns
`422 validation_failed`. `OnHold → PendingVerification` is not allowed; resume first.
Hold and resume reasons are written both to `report_history` and to the internal work
log as `Hold` / `Resume` entries.

`to: "Assigned"` is rejected here — selection of a department and technician belongs
to `POST /reports/{id}/assign`. `200` returns the updated report. Errors:
`409 invalid_transition`, `409 stale_row` (refetch and retry), `403 forbidden`
(wrong role or not the assignee), `404 report_not_found`, `422 validation_failed`
(missing `rowVersion`, missing reason, or invalid/foreign evidence).

### Admin verification decisions

`POST /reports/{id}/resolve` and `POST /reports/{id}/return-to-work` are thin aliases
over the status handler. They never accept a target status in the body:

```json
{ "note": "Cable still flickers; please replace the whole run.", "rowVersion": "24815" }
```

Both require `rowVersion` and an Admin bearer token. `resolve` accepts an optional note;
`return-to-work` rejects a blank or whitespace-only `note` with `422 validation_failed`
(key `note`). A report must still be `PendingVerification`; any other status returns
`409 invalid_transition`, so these aliases cannot start, hold or resolve work that was
never submitted. A changed row returns `409 stale_row` with the same recovery path as
`PATCH /status`; the token is checked before the status guard, so a concurrent status
change also reports `stale_row` rather than hiding behind `invalid_transition`. Both decisions append a `report_history` row with the acting admin as
`changedById`; the return reason is stored in that row's `note`. Internal work updates
are not written by verification decisions.

### POST `/reports/{id}/assign`

```json
{
  "departmentId": "00000000-0000-0000-0000-000000000203",
  "technicianId": "00000000-0000-0000-0000-000000000104",
  "priority": "High",
  "note": "Projector is under IT warranty.",
  "rowVersion": "24815"
}
```

Admin only. Creates the assignment, ends any previous active one, sets
`current_assignee_id` and `assigned_department_id`, moves status to `Assigned`, writes
history and notifies the technician. Allowed from `UnderReview`, `OnHold`, `Reopened`
or as a reassignment from `Assigned`. Move `InProgress` back to `UnderReview` first;
`Submitted` must also be triaged to `UnderReview` first. `departmentId` may be omitted
to use the category default, but the technician must have that department as their
`users.department_id`. `priority` may be included to override the SLA class, but then
`note` is a required reason. Errors:
`404 technician_not_found | department_not_found | report_not_found`,
`409 report_closed | stale_row | invalid_transition`, `422 validation_failed` for a
wrong-tenant/non-technician user, a technician outside the selected department, or a
priority change without a reason.

### Technician work log

`GET /reports/{id}/work-updates` returns newest-first entries from the existing
`work_updates` table. Students cannot read it; another technician's task returns
`404 report_not_found`, matching report detail. Each entry contains `id`, `type`
(`Note`, `StatusChange`, `Hold`, `Resume`), `description`, `statusFrom`, `statusTo`,
`minutesSpent`, `isInternal`, `createdAt` and the `author` user reference.

```http
POST /api/v1/reports/{id}/work-updates
Content-Type: application/json

{ "description": "Checked the ceiling tile above Room 204." }
```

```http
POST /api/v1/reports/{id}/work-updates/time
Content-Type: application/json

{ "minutes": 45, "description": "Replaced the HDMI cable." }
```

Both return `201` with the created entry. The author, tenant and active assignment
are taken from the bearer token; a client cannot supply `authorId`. Work updates are
append-only and do not change `rowVersion`. They are accepted only while the report
is `InProgress` or `OnHold`, so the task must be accepted first. Errors:
`403 forbidden` for students/other roles, `404 task_not_found` when there is no active
assignment for this technician, `404 report_not_found` for another technician's task,
`409 invalid_status` before acceptance, and `422 validation_failed` for an empty or
over-long description or `minutes` outside 1–1440. Time entries use `type: "Note"`
with `minutesSpent` populated because the schema has no separate time-log type.

`Hold` and `Resume` entries are written automatically by `POST /reports/{id}/hold`
and `/resume`; the reason supplied to those shortcuts becomes the entry description.
Clients never send `type: "Hold"` or `type: "Resume"` to the work-update endpoints.

### PATCH `/reports/{id}/priority`

```json
{
  "priority": "Urgent",
  "reason": "Lab is closed and the exam starts tomorrow.",
  "rowVersion": "24815"
}
```

Admin only. Recomputes `dueAt` from `submittedAt` using the category SLA capped by the
priority, and writes the reason to `report_history.note` with unchanged old/new status.
Errors: `409 priority_unchanged | report_closed | stale_row`,
`422 validation_failed` when `reason` or `rowVersion` is missing.

### POST `/reports/{id}/withdraw`

```json
{ "rowVersion": "24815" }
```

Reporter only, before work starts. Equivalent to `PATCH /status` with
`to: "Withdrawn"`; exposed as a shortcut for the student detail screen. Errors:
`403 forbidden`, `409 invalid_transition | stale_row`, `422 validation_failed`.

### GET `/assignments/my`

```json
{
  "items": [
    {
      "assignmentId": "…0801",
      "reportId": "…0701",
      "referenceNumber": "WSU-2026-000001",
      "title": "Projector does not turn on",
      "status": "InProgress",
      "priority": "High",
      "dueAt": "2026-11-26T09:14:03Z",
      "isOverdue": true,
      "locationName": "Room 204",
      "buildingName": "Block B",
      "categoryName": "IT and Equipment",
      "assignedAt": "2026-11-25T10:14:03Z",
      "acceptedAt": "2026-11-25T11:14:03Z",
      "rowVersion": "24815"
    }
  ],
  "nextCursor": null,
  "total": 1
}
```

`status=active` (default in the mobile app) includes assigned, in-progress, on-hold and
pending-verification work. `status=history` contains completed (`Resolved`) work.
Both use the technician ordering: overdue first, then `dueAt` ascending (no deadline
last), then higher priority and a stable id tie-breaker. `rowVersion` comes from the
report and must be sent with every status action. This is the technician's whole
world; no other reports are visible.

### Technician task shortcuts

These all reuse `PATCH /reports/{id}/status` internally, so the transition table and
`409 stale_row` behaviour are identical:

```http
POST /api/v1/reports/{id}/accept      { "rowVersion": "24815" }
POST /api/v1/reports/{id}/hold        { "note": "Waiting for parts", "rowVersion": "24815" }
POST /api/v1/reports/{id}/resume      { "note": "Part arrived", "rowVersion": "24815" }
POST /api/v1/reports/{id}/submit      { "evidenceMediaIds": ["…"], "note": "Replaced cable", "rowVersion": "24815" }
```

`submit` also accepts an empty `evidenceMediaIds` list when the technician already has
a `Completion` photo on that report. A held task cannot be submitted until it is
resumed. Notes and time logs are written through the work-update endpoints, not here.

### POST `/reports/{id}/images`

`multipart/form-data` with `file` and `kind` (`Problem` | `Completion`).

`201`

```json
{
  "id": "…", "kind": "Problem", "url": "/api/v1/media/…/content?expires=…&sig=…",
  "contentType": "image/jpeg", "width": 1600, "height": 1200, "byteSize": 284133,
  "uploadedByMe": true
}
```

The server sniffs magic bytes (the declared `Content-Type` is ignored), rejects more
than 40 MP, strips EXIF/GPS, auto-orients, downscales only when the longest edge
exceeds 1600 px, and re-encodes to JPEG q82. `uploadedByMe` is computed per caller
(and per viewer on report detail): only photos the current user uploaded are `true`,
so the phone submits its own completion evidence instead of a colleague's.
`url` is an HMAC-signed capability valid
for 10 minutes; it needs no bearer token, so it works in an `<img>` tag. `GET
/media/{id}` authorises the caller and 302s to the same URL. Tampering or expiry
returns `403`; a missing file returns `404 media_missing`.

`413 upload_too_large` (> 10 MB or > 40 MP) · `415 unsupported_media_type` (not
jpeg/png/webp by magic bytes) · `422 too_many_images` (max five photos per report).

### GET `/analytics/overview`

Admin only; no query parameters in this slice. The dashboard maps these fields
directly to its KPI cards: `submittedToday`, `open`, `overdue`, `resolvedThisWeek`.

```json
{
  "submittedToday": 12,
  "open": 41,
  "overdue": 7,
  "resolvedThisWeek": 28,
  "averageResolutionHours": 31.5,
  "byStatus": [{ "status": "Submitted", "count": 9 }],
  "last7Days": [{ "date": "2026-11-23", "submitted": 4, "resolved": 2 }],
  "satisfaction": { "average": 4.3, "count": 52 }
}
```

Every number is computed for the caller's university only. `open` and `overdue` use
the same status set as the queue; `resolvedThisWeek` counts `resolved_at` in the last
seven days. Detailed breakdown/trend endpoints are not part of this slice. Definitions
are in `domain-model.md` §2.7.

## 3.4 Rate limits

| Endpoint group | Limit | Key |
|---|---|---|
| `POST /auth/login` | 15 / min | IP |
| `POST /auth/register` | 10 / min | IP |
| `POST /auth/forgot-password` | 5 / min | IP |
| `POST /auth/refresh` | 30 / hour | user (planned) |
| `GET /facilities/{token}` | 30 / min | IP |
| `POST /reports` | 10 / hour | user (planned) |
| `POST /reports/{id}/images` | 30 / hour | user (planned) |
| Everything else | 600 / min | user (planned) |

Exceeding returns `429 rate_limited` with `Retry-After: 60` and a problem+json body.
The limits that are enforced today live in one global partitioned limiter in
`Program.cs`, selected by request path, because MVC endpoint rate-limiter attributes
are not available in this .NET 10 build; each policy uses its own 60-second fixed
window. Rows marked *planned* are documented targets that are not enforced yet.
Sign-in additionally has the per-account lockout (5 failures → 15 minutes) in
`LoginHandler`, so guessing one account is stopped even before the IP limit bites.

## 3.5 What the API deliberately does not expose

- No endpoint returns a raw QR token after creation. The token is shown once at
  generation and is embedded in the stored PDF; after that only the hash and the
  last-five-character hint exist in the database.
- No endpoint accepts `universityId`, `reporterId`, `status`, `referenceNumber`,
  `dueAt`, `resolvedAt` or `createdAt` from a client.
- No bulk delete. No hard delete of reports.
- No cross-tenant search, even for SuperAdmin.
