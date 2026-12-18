# 6. Screen inventory

The original concept document is the visual baseline. This file is the build map:
route → purpose → endpoints → required states. If a screen is not here, it is not in
the MVP.

## 6.1 Navigation

**Student (Flutter, bottom bar):** Home · My Reports · Scan (centre, raised) · Alerts · Profile
**Technician (Flutter, bottom bar):** Tasks · History · Alerts · Profile
**Admin (React, sidebar):** Dashboard · Reports · Verification · Facilities · Buildings ·
Departments · Technicians · Analytics · Users · Settings
**SuperAdmin (React, sidebar):** the Admin set plus Universities; no report content.

The Scan button is the only raised, coloured action in the student app. It is the
product's primary verb.

## 6.2 Student application

| Route | Screen | Purpose | Endpoints | Required states |
|---|---|---|---|---|
| `/login` | Login | University ID or email + password, forgot password, link to create account | `POST /auth/login`, `POST /auth/forgot-password` | loading, wrong credentials, locked account, pending/rejected approval, no network |
| `/forgot-password` | Forgot password | Email + optional university code | `POST /auth/forgot-password` | unknown email (same neutral response), dev token, no network |
| `/reset-password` | Reset password | Single-use token + new password | `POST /auth/reset-password` | invalid/expired token, validation |
| `/register` | Register | Choose Student / Teacher / Community member, then university ID (student, teacher) or join code (community) | `POST /auth/register` | validation, duplicate email, wrong ID prefix, bad or closed join code, disabled registration, "request sent" confirmation |
| `/home` | Home | Greeting, scan CTA, report CTA, "Is your problem solved?" prompt, 3 counters, recent activity | `GET /reports?limit=5`, `GET /reports?status=Resolved`, `GET /me` | empty (first-time), loading skeleton, error |
| `/scan` | QR scanner | Camera, torch, manual code entry | `GET /facilities/{token}` | permission denied, invalid code, revoked code, offline, rate limited (429) |
| `/facilities/:token` | Facility card | Confirm location, choose "Report here" | `GET /facilities/{token}` | inactive facility, revoked/replaced code, rate limited (429) |
| `/report/new` | Report form | Title, category, location (locked if scanned), description, photos, priority | `GET /locations`, `POST /reports`, `POST /reports/{id}/images` | validation, upload failure, duplicate warning, offline draft |
| `/reports` | My reports | List with status filter chips | `GET /reports` | empty, loading, error, pull-to-refresh |
| `/reports/:id` | Report detail | Status, timeline (embedded), photos, inline "Is the problem solved?" card on approved reports | `GET /reports/{id}`, `POST /reports/{id}/feedback` | loading, not found, withdrawn, already submitted |
| inline | Feedback | 1–5 stars + optional comment after approval | `POST /reports/{id}/feedback` | already submitted, validation, save failure |
| `/notifications` | Alerts | Inbox, unread badge | `GET /notifications`, `POST /notifications/{id}/read` | empty, loading |
| `/profile` | Profile | Name, university, role, change password, logout | `GET /me`, `POST /me/password`, `POST /auth/logout` | — |
| `/change-password` | Change password | Current + new password | `POST /me/password` | wrong current password, validation, signed-out confirmation |

**Report form rules (student-facing):**

- Title 5–160 chars, live counter.
- Category is a horizontal chip list, not a dropdown — 6 categories fit on one screen.
- Location shows "Block B · Room 204" with a "change" affordance only when not scanned.
- Description 10–4000 chars.
- Up to 5 photos, each ≤ 10 MB, camera or gallery.
- Priority defaults from the category and is shown as "Normal · usually fixed in 3 days",
  not as a raw enum. Students may raise it; the admin may override.
- Submit is disabled while uploading, with per-photo progress.
- On success: a confirmation sheet with the reference number and "Track this report".

## 6.3 Technician application

| Route | Screen | Purpose | Endpoints | Required states |
|---|---|---|---|---|
| `/login` | Login | Same as student, technician flavor | `POST /auth/login` | as student, plus `/forgot-password` and `/reset-password` |
| `/tasks` | My tasks | Overdue first, then due date; pull to refresh | `GET /assignments/my?status=active` | empty ("no tasks assigned"), loading, error |
| `/tasks/:id` | Task detail | Problem, photos, location, history and inline actions | `GET /reports/{id}`, `GET /reports/{id}/work-updates` | loading, already reassigned (404), stale row (409) |
| inline | Accept | Confirm and start | `POST /reports/{id}/accept` | stale row (409) |
| inline | Add note / log time | Internal note or 1–1440 minutes | `POST /reports/{id}/work-updates`, `/work-updates/time` | validation |
| inline | Hold / resume | Required reason, written to the work log | `POST /reports/{id}/hold`, `/resume` | stale row, invalid transition |
| inline | Complete | Completion photo(s) + optional summary, "Send fix to admin" | `POST /reports/{id}/images` (`kind=Completion`), `POST /reports/{id}/submit` | evidence required, upload failure |
| `/history` | History | Completed work, same overdue-first ordering | `GET /assignments/my?status=history` | empty |
| `/profile` | Profile | Name, department, logout | `GET /me` | — |

The app is one Flutter client with role-aware navigation: students see Home, My Reports,
Scan and Profile; technicians see My Tasks, Work History and Profile. Admins use the web
dashboard. A technician never sees a "Resolve" button.

**Rules:** The final action is "Send fix to admin", and the confirmation says what
happens next ("Fix sent to the admin for approval"). This wording is deliberate — it
prevents the expectation that the job is closed. The web admin reviews the completion
photo before approving; only then does the reporter get the feedback question.

## 6.4 Administration dashboard

| Route | Screen | Purpose | Endpoints |
|---|---|---|---|
| `/login` | Login | Admin sign-in | `POST /auth/login` |
| `/dashboard` | Dashboard | 4 KPI cards, overdue list, recent submissions, 7-day sparkline | `GET /analytics/overview` (Admin), `GET /reports?limit=100` (KPI fallback for other roles) |
| `/reports` | Report queue | Search, filters, saved view in URL, cursor pagination, bulk-free table | `GET /reports?status=&buildingId=&categoryId=&priority=&overdueOnly=&q=&cursor=&limit=` |
| `/reports/:id` | Report detail | Photos, timeline, assignment panel, priority override, status actions | `GET /reports/{id}`, `PATCH /reports/{id}/status`, `POST /reports/{id}/assign`, `PATCH /reports/{id}/priority`, `POST /reports/{id}/withdraw`, `GET /departments` |
| `/verification` | Verification queue (Admin) | Only `PendingVerification` reports; reference, location, category, priority, assignee, department, dates, filters and cursor paging | `GET /reports/verification`, `GET /buildings`, `GET /categories` |
| `/verification/:id` | Verification detail (Admin) | Problem, completion photos, internal work notes/time logs, history, Approve fix and Return with reason | `GET /reports/{id}`, `GET /reports/{id}/work-updates`, `POST /reports/{id}/resolve`, `POST /reports/{id}/return-to-work` |
| `/facilities` | Facilities | Tree by building, real `hasActiveQr` per room, new-location form | `GET /buildings`, `GET /locations`, `POST /locations` |
| `/facilities/:id` | Facility detail | Details, QR generate/rotate/revoke, one-time token modal, label download | `GET /locations/{id}`, `GET /locations/{id}/qr`, `POST /locations/{id}/qr`, `POST /locations/{id}/qr/revoke`, `GET /locations/{id}/qr/label.pdf` |
| `/buildings` | Buildings | CRUD, activate/deactivate | `GET/POST/PATCH /buildings` |
| `/departments` | Departments (placeholder) | Assignment routing reference; CRUD planned | `GET /departments` |
| `/technicians` | Technicians | List with department, workload, active toggle | `GET /users`, `PATCH /users/{id}` |
| `/analytics` | Analytics (placeholder) | Detailed breakdowns planned; dashboard already shows overview | `GET /analytics/overview` |
| `/users` | Users | Create admin/technician, roles, department, password reset, active toggle | `GET/POST /users`, `PATCH /users/{id}` |
| `/change-password` | Change password | Current + new password | `POST /me/password` |
| `/universities` | Universities (SuperAdmin) | List + provision tenants | `GET/POST /universities` |
| `/settings` | Settings | University profile, categories + SLA, notification defaults | `GET/PATCH /categories`, `GET /me` |

**Report queue columns:** Reference · Title · Location · Category · Priority · Status ·
Assignee · Submitted · Due (red when overdue). Filters: status, building, category,
priority, assignee, date range, "overdue only". Search matches reference, title and
location. The filter state lives in the URL so a supervisor can send a link.

**Report detail layout:** two columns. Left: title, description, photos, timeline.
Right: status card with the next allowed actions, assignment card, priority override,
reporter contact, SLA countdown. The assignment card loads active departments on demand,
then shows only active technicians whose `departmentId` matches the selected department;
changing the department resets the technician choice. Assignment is disabled while the
report is `Submitted` (“Start reviewing this report first”) or `InProgress` (“Move an
in-progress report back to review before assigning it”). Assigning a priority change
requires a note. Destructive-looking actions (Reject, Reopen, Hold) are secondary and
require a reason in a modal. Every action sends `rowVersion`; a `409 stale_row` response
replaces the action form with a refresh banner so the supervisor cannot silently
overwrite a colleague's edit.

**Verification queue:** a first-class Admin route, not a bookmarked filter. It shows
only awaiting-check reports, carries `rowVersion` into the detail link, and exposes
loading, empty, error+retry, refresh and load-more states. The detail screen shows the
problem, building and room, category and priority, assigned technician and department,
completion photos, the internal work-note/time-log trail and the report history in one
place. Approve fix needs no note; Return to InProgress disables its action until a reason
is typed. A `409 stale_row` replaces the decision form with a refresh banner; after a
successful decision the report is removed from the queue on refresh and a success
message links back. Non-admins are stopped by the route guard and by the API.

**Approval → feedback loop:** the technician's "Send fix to admin" action is the
existing `submit` call with a `Completion` photo. Approval is the `resolve` decision,
relabelled "Approve fix" because that is what it means to the two other roles. Once the
report is `Resolved`, the student home shows "Is your problem solved?" for reports with
`hasFeedback = false`, and the report detail repeats the question with 1–5 stars and an
optional comment. Submitting removes the prompt; the answer stays on the detail screen
and in analytics. The mobile web shell shows a visible recovery message if Flutter
fails to start instead of leaving a blank page.

**Users:** the create dialog requires a department when the Technician role is selected.
The roles dialog is now “Roles & department” and writes both in one PATCH; the table
shows the resolved department name for every account.

**QR modal:** shows a live QR preview of the scan URL, the full token, the last-five
short code, and a warning that the token is displayed once. Rotating or revoking
requires typing the room code to confirm — this is the one place where an accidental
click destroys a printed label. The modal offers an immediate A6 label download; the
stored PDF can be reprinted later from the detail page.

**Browser QR fallback (`/f/:token`):** an unauthenticated landing page that resolves the
same token as the scanner. It shows the room and university, or "This code has been
replaced" for `410 qr_revoked`, and links to sign-in. On mobile the same URL opens the
facility card through an app link (`unifix://f/{token}` fallback), declared in the
Android manifest and iOS `Info.plist` alongside the camera permission.

## 6.5 Status presentation

One vocabulary everywhere (API enum in brackets):

| Status | Label shown | Colour | Student explanation |
|---|---|---|---|
| `Submitted` | Submitted | Grey | "Waiting for the maintenance office to review it." |
| `UnderReview` | Being reviewed | Blue | "The office is deciding who should fix it." |
| `Assigned` | Assigned | Indigo | "A technician has been given the job." |
| `InProgress` | In progress | Amber | "Someone is working on it." |
| `OnHold` | On hold | Orange | "Waiting for parts or access. Reason shown." |
| `PendingVerification` | Awaiting check | Purple | "The technician finished; a supervisor is checking." |
| `Resolved` | Resolved | Green | "Fixed and verified. Tell us how it went." |
| `Rejected` | Not accepted | Red | "Not accepted. Reason shown." |
| `Reopened` | Reopened | Red-orange | "Reopened because the problem came back." |
| `Withdrawn` | Withdrawn | Grey | "You cancelled this report." |

Never show a raw enum to a user. The mapping lives in one shared file per client
(`statusLabels`), tested for completeness against the enum.

## 6.6 Design tokens

| Token | Value | Use |
|---|---|---|
| `--primary` | `#0F766E` | Primary actions, active nav |
| `--primary-ink` | `#FFFFFF` | Text on primary |
| `--surface` | `#FFFFFF` / dark `#111827` | Cards |
| `--bg` | `#F8FAFC` / dark `#0B1220` | Page background |
| `--danger` | `#DC2626` | Overdue, reject, destructive |
| `--warning` | `#D97706` | On hold, due soon |
| `--success` | `#16A34A` | Resolved |
| Radius | 12 px cards, 8 px inputs | — |
| Spacing | 4 px scale | — |
| Type | Inter / Noto Sans Ethiopic fallback | 16 px body minimum on mobile |
| Touch target | ≥ 48 px | Technician app especially |

Accessibility floor: WCAG 2.1 AA contrast, 16 px minimum body text, every icon has a
label, every form field has a visible label (not placeholder-only), and the dashboard is
fully keyboard navigable.

## 6.7 States that must exist on every data screen

Empty, loading (skeleton, not spinner-only), error with retry, offline, and
permission-denied. A screen that only renders the happy path is not done — see the
definition of done in `delivery-plan.md` §4.4.
