# Running the UniFix prototype

Three parts: the API + PostgreSQL, the React admin dashboard, and the Flutter app.
The API creates the schema, seeds demo data and replays idempotent deltas from
`db/migrations/*.sql` on first boot, so there is no separate migration step.

## 1. Backend + database

### Option A — Docker (simplest)

```bash
docker compose up --build
```

API: <http://localhost:5080>  ·  OpenAPI (dev): <http://localhost:5080/openapi/v1.json>

### Option B — local PostgreSQL

Requires PostgreSQL 16+ on `localhost:55432` (or edit
`src/UniFix.Api/appsettings.json`).

```bash
cd src/UniFix.Api
dotnet run
```

The API listens on <http://localhost:5080>. On first start it applies
`db/schema.sql`, `db/seed.sql` and each `db/migrations/*.sql` automatically. Applied
migrations are recorded in `schema_migrations`, so they are only replayed once.

To apply the SQL by hand instead:

```bash
psql -h localhost -p 55432 -U postgres -d unifix -f db/schema.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/seed.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/001_week1_identity.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/002_week2_labels.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/003_week3_reporting.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/004_week4_administration.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/005_technician_departments.sql
psql -h localhost -p 55432 -U postgres -d unifix -f db/migrations/006_work_update_type_cast.sql
```

## 2. Demo accounts

Password for every seeded account: `Passw0rd!`

| Role | Tenant | Email |
|---|---|---|
| SuperAdmin | platform | `super@unifix.local` |
| Admin | WSU | `admin@wsu.edu.et` |
| Technician | WSU | `yohannes.tech@wsu.edu.et` |
| Technician | WSU | `meseret.tech@wsu.edu.et` |
| Technician | WSU | `tesfaye.tech@wsu.edu.et` |
| Student | WSU | `hana.student@wsu.edu.et` |
| Student | WSU | `dawit.student@wsu.edu.et` |
| Admin | DU | `admin@du.edu.et` |
| Student | DU | `student@du.edu.et` |

The SuperAdmin has no tenant and cannot read report content. Dessie University (DU)
is an empty second tenant used to prove isolation: its admin sees no WSU reports.

Each technician is mapped to exactly one department, so the assignment panel only
offers staff who can work on that department's reports. The seeded WSU technicians are:

| Department | Technicians |
|---|---|
| Electrical Maintenance | `tesfaye.tech@wsu.edu.et`, `abel.tech@wsu.edu.et`, `firehiwot.tech@wsu.edu.et` |
| Plumbing | `meseret.tech@wsu.edu.et`, `kaleb.tech@wsu.edu.et`, `samrawit.tech@wsu.edu.et` |
| IT Services | `yohannes.tech@wsu.edu.et`, `biniam.tech@wsu.edu.et`, `ruth.tech@wsu.edu.et` |
| Cleaning and Sanitation | `netsanet.tech@wsu.edu.et`, `tigist.tech@wsu.edu.et`, `amanuel.tech@wsu.edu.et` |
| General Maintenance | `elias.tech@wsu.edu.et`, `senayit.tech@wsu.edu.et`, `daniel.tech@wsu.edu.et` |

A report must be in `UnderReview` before an assignment is accepted. On the detail page,
`Submitted` reports show “Start reviewing this report first”, and `InProgress` reports
show “Move an in-progress report back to review before assigning it.”

### Password reset in development

There is no SMTP provider in the prototype. With the default `Development`
environment, `Identity:ReturnResetTokenInResponse` is `true`: `POST
/api/v1/auth/forgot-password` returns `{ "token": "…" }` so you can complete the flow
without an inbox. Both clients reveal that token only in this mode and offer a link
to the reset screen. In production the setting is `false` and the response is
`{ "token": null }`; delivery is out of band. Tokens expire after 60 minutes and
are single-use.

Seeded QR tokens (type these into the scanner's manual entry to simulate a scan):
`UF-B204-X7K92`, `UF-A101-Q3M4P`, `UF-A105-R8T2N`, `UF-ALAB2-K9W5D`,
`UF-B210-H4V6B`, `UF-BWC2M-P2J8S`, `UF-LIBRH-N5C3F`, `UF-LIBCC-G7Z1L`,
`UF-D1WC-M6B9Y`, `UF-D1112-W2R7Q`.

Seeded codes were inserted before label storage existed, so their
`GET /locations/{id}/qr/label.pdf` returns `404 label_not_found` until you rotate
them with `POST /locations/{id}/qr` (Admin only). Rotation renders and stores a
fresh A6 PDF and returns the new token **once**. `App:BaseUrl` (default
`http://localhost:5173`) is baked into every generated QR URL and label.

## 3. Admin dashboard (React)

```bash
cd web
npm install
npm run dev
```

Open <http://localhost:5173>. It reads `VITE_API_BASE_URL` (default
`http://localhost:5080/api/v1`); copy `.env.example` to `.env` to override.

The **Users** screen (Admin/SuperAdmin) creates accounts, edits roles, resets
passwords and deactivates/reactivates users. The **Universities** screen appears
only for SuperAdmin and provisions new tenants. `/forgot-password`,
`/reset-password` and `/change-password` complete the auth flow. Routes are guarded
by role, and the API applies the same guard independently.

## 4. Mobile app (Flutter)

```bash
cd mobile
flutter pub get
# in a browser: use the web-server device, then open http://localhost:8080
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080 \
  --dart-define=API_BASE_URL=http://localhost:5080/api/v1
```

`flutter run -d chrome` also works, but its debug socket can fail and stop the server;
`-d web-server` keeps serving at `http://localhost:8080` independently of the browser.
If a tab goes blank, reload it. The web shell shows a recovery message after 12 seconds
when Flutter never starts; if it stays there, restart the dev server above.

Without an override, mobile builds use `https://unifix-api-58jc.onrender.com/api/v1`.
For an Android emulator using the local server, pass
`--dart-define=API_BASE_URL=http://10.0.2.2:5080/api/v1`.
Camera scanning needs a real device or an emulator with a virtual camera; on web and
desktop use the manual code entry fallback.

The sign-in screen links to **Forgot password?**; the profile screen links to
**Change password**. Tokens are stored in `flutter_secure_storage`, refreshed once
on a 401 and replayed transparently.

A scanned `https://<host>/f/{token}` URL is handled as an app link: the Android
manifest and iOS `Info.plist` declare the `unifix://f/{token}` fallback scheme and
the camera permission prompt. On a device the facility card opens directly,
even before sign-in; reporting from it still requires authentication. The scanner
and facility screens have explicit "Too many attempts" (429) states.

## 5. Smoke test the API

```bash
# login
curl -s http://localhost:5080/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@wsu.edu.et","password":"Passw0rd!"}'

# use the accessToken from the response
curl -s http://localhost:5080/api/v1/reports?limit=5 \
  -H "Authorization: Bearer <accessToken>"

# anonymous QR resolution
curl -s http://localhost:5080/api/v1/facilities/UF-B204-X7K92
```

The full blueprint lifecycle is `POST /reports` (student) → `PATCH /reports/{id}/status`
with `UnderReview` (admin) → `POST /reports/{id}/assign`
(admin) → `PATCH /reports/{id}/status` with `InProgress` then
`PendingVerification` (technician) → admin verification decision →
`POST /reports/{id}/feedback` (student). Week 5 ended at `PendingVerification`;
Week 6 Slice 1 adds the admin decision step. Each status change must send the
`rowVersion` returned by the previous response; technicians cannot self-verify and
a report accepts feedback only once.

```bash
# admin verification queue (Admin only, PendingVerification reports)
curl -s 'http://localhost:5080/api/v1/reports/verification?limit=25' \
  -H "Authorization: Bearer <adminAccessToken>"

# resolve the completed work
curl -s -X POST "http://localhost:5080/api/v1/reports/$ID/resolve" \
  -H "Authorization: Bearer <adminAccessToken>" -H 'Content-Type: application/json' \
  -d '{"rowVersion":"<rowVersion from the last read>"}'

# return it to the technician for more work (reason required)
curl -s -X POST "http://localhost:5080/api/v1/reports/$ID/return-to-work" \
  -H "Authorization: Bearer <adminAccessToken>" -H 'Content-Type: application/json' \
  -d '{"note":"Replace the whole cable run.","rowVersion":"<rowVersion from the last read>"}'
```

Both decision routes require an Admin token and a report still in `PendingVerification`;
a changed `rowVersion` returns `409 stale_row`. The Admin dashboard route is
`/verification` (detail at `/verification/:id`).

Identity checks worth repeating:

```bash
# a second tenant sees no WSU reports
TOKEN=$(curl -s http://localhost:5080/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@du.edu.et","password":"Passw0rd!"}' | jq -r .accessToken)
curl -s http://localhost:5080/api/v1/reports -H "Authorization: Bearer $TOKEN"

# platform operator lists tenants; a university admin gets 403
SUPER=$(curl -s http://localhost:5080/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"super@unifix.local","password":"Passw0rd!"}' | jq -r .accessToken)
curl -s http://localhost:5080/api/v1/universities -H "Authorization: Bearer $SUPER"
```

### Week 2 facility/QR checks

With the admin token from above, the whole label lifecycle can be exercised from
the command line:

```bash
# create a location under an existing building
curl -s http://localhost:5080/api/v1/locations \
  -H "Authorization: Bearer <accessToken>" -H "Content-Type: application/json" \
  -d '{"buildingId":"<building-id>","parentLocationId":null,"name":"Room 204","code":"B-204","type":"Room","floorLabel":"2","description":null}'

# issue a code (copy the one-time token from the response)
curl -s -X POST http://localhost:5080/api/v1/locations/<location-id>/qr \
  -H "Authorization: Bearer <accessToken>"

# scan it anonymously → 200 with the room name
curl -s http://localhost:5080/api/v1/facilities/<token>

# download the printable A6 label (starts with %PDF, MediaBox 420 x 298 pt)
curl -s -o label.pdf http://localhost:5080/api/v1/locations/<location-id>/qr/label.pdf \
  -H "Authorization: Bearer <accessToken>"

# revoke → old token now returns 410 qr_revoked; rotate → new token returns 200
curl -s -X POST http://localhost:5080/api/v1/locations/<location-id>/qr/revoke \
  -H "Authorization: Bearer <accessToken>" -H "Content-Type: application/json" \
  -d '{"reason":"Damaged label"}'
curl -s -X POST http://localhost:5080/api/v1/locations/<location-id>/qr \
  -H "Authorization: Bearer <accessToken>"
```

The facility lookup is rate-limited to 30 requests/minute/IP. The 31st request
returns `429 rate_limited` with `Retry-After: 60`. Two simultaneous rotations of
the same location yield one `200` and one `409 qr_rotation_conflict`; exactly one
code stays active.

### Week 3 reporting checks

Use the student token for submission and the admin token for the queue. `locationId`
can come from a facility lookup (`locationId` in the response) or the locations list.

```bash
# no warning before the first report at this room + category
curl -s "http://localhost:5080/api/v1/reports/duplicate-hint?locationId=<location-id>&categoryId=<category-id>" \
  -H "Authorization: Bearer <student-token>"

# submit once; replaying the same key returns the same 201 and the same id
curl -s -X POST http://localhost:5080/api/v1/reports \
  -H "Authorization: Bearer <student-token>" -H "Idempotency-Key: $(uuidgen)" \
  -H "Content-Type: application/json" \
  -d '{"title":"Projector does not turn on","categoryId":"<category-id>","locationId":"<location-id>","description":"Power LED stays red.","priority":"High","qrToken":null}'

# after submission the hint reports the open report (it never blocks submission)
curl -s "http://localhost:5080/api/v1/reports/duplicate-hint?locationId=<location-id>&categoryId=<category-id>" \
  -H "Authorization: Bearer <student-token>"

# upload a photo (magic bytes decide the format; output is JPEG, max edge 1600)
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/images \
  -H "Authorization: Bearer <student-token>" \
  -F "file=@photo.png;type=image/png" -F "kind=Problem"

# authorised GET 302s to a 10-minute signed URL; the URL itself needs no token
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' \
  http://localhost:5080/api/v1/media/<media-id> -H "Authorization: Bearer <student-token>"
curl -s -o photo.jpg http://localhost:5080/api/v1/media/<media-id>/content?expires=...&sig=...
```

Errors to expect: `409 duplicate_idempotency_key` (same key, different body),
`422 location_mismatch` (stale QR token pointing at another room), `413
upload_too_large`, `415 unsupported_media_type`, `422 too_many_images` (max five per
report), `403` for a tampered or expired media signature.

### Week 4 administration checks

Keep the `rowVersion` from each response and send it with the next write; a stale token
returns `409 stale_row`. The student token submits, the admin token triages and
assigns, and the technician token starts work.

```bash
# admin triage
curl -s -X PATCH http://localhost:5080/api/v1/reports/<report-id>/status \
  -H "Authorization: Bearer <admin-token>" -H "Content-Type: application/json" \
  -d '{"to":"UnderReview","note":"Triage","rowVersion":"<version-from-create>"}'

# assignment panel lookups; pick a technician whose departmentId matches the department
curl -s http://localhost:5080/api/v1/departments -H "Authorization: Bearer <admin-token>"
curl -s http://localhost:5080/api/v1/users -H "Authorization: Bearer <admin-token>"
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/assign \
  -H "Authorization: Bearer <admin-token>" -H "Content-Type: application/json" \
  -d '{"departmentId":"<it-department-id>","technicianId":"<it-technician-id>","priority":"High","note":"IT warranty","rowVersion":"<version-from-triage>"}'
# assigning a technician from another department returns 422 validation_failed

# the technician now sees it
curl -s http://localhost:5080/api/v1/reports/<report-id> \
  -H "Authorization: Bearer <technician-token>"
curl -s "http://localhost:5080/api/v1/reports?overdueOnly=true&priority=High&q=projector&limit=25" \
  -H "Authorization: Bearer <admin-token>"

# concurrent edit: both admins loaded the same rowVersion, only the first wins
curl -s -X PATCH http://localhost:5080/api/v1/reports/<report-id>/status \
  -H "Authorization: Bearer <admin-token>" -H "Content-Type: application/json" \
  -d '{"to":"Resolved","note":"Fixed","rowVersion":"<same-version>"}'
curl -s -X PATCH http://localhost:5080/api/v1/reports/<report-id>/status \
  -H "Authorization: Bearer <admin2-token>" -H "Content-Type: application/json" \
  -d '{"to":"Resolved","note":"Fixed","rowVersion":"<same-version>"}'
# second response: 409 with code "stale_row"; report_history has one Resolved row

curl -s http://localhost:5080/api/v1/analytics/overview \
  -H "Authorization: Bearer <admin-token>"
```

The web queue saves `status`, `buildingId`, `categoryId`, `priority`, `q` and
`overdueOnly` in the URL, so the same query string can be shared. KPI cards use the
overview response for Admin; other roles get counts from their own visible reports.
Migration 004 installs the implicit `text → notification_type` cast needed by the
assignment notification. Migration 005 adds `users.department_id`, maps the seeded
technicians to departments and adds more technicians; clean installations receive both
from `db/schema.sql` and `db/seed.sql`.

### Week 5 technician checks

Use `yohannes.tech@wsu.edu.et` as the assigned technician. The phone's My Tasks and
Work History screens both call `/assignments/my`; `active` is ordered overdue first,
then earliest deadline, and `history` is completed work.

```bash
# assigned-only task list (other technicians get 404, students get 403)
curl -s "http://localhost:5080/api/v1/assignments/my?status=active&limit=25" \
  -H "Authorization: Bearer <technician-token>"

# accept, hold, resume and submit; each needs the latest rowVersion from GET /reports/{id}
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/accept \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"rowVersion":"<version>"}'
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/hold \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"note":"Waiting for parts","rowVersion":"<version>"}'
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/resume \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"note":"Part arrived","rowVersion":"<version>"}'

# internal work log: students get 403, other technicians get 404
curl -s http://localhost:5080/api/v1/reports/<report-id>/work-updates \
  -H "Authorization: Bearer <technician-token>"
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/work-updates \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"description":"Replaced HDMI switcher"}'
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/work-updates/time \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"minutes":25}'

# upload evidence as Completion, then submit; held tasks return 409 invalid_transition
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/images \
  -H "Authorization: Bearer <technician-token>" \
  -F "file=@finished.jpg;type=image/jpeg" -F "kind=Completion"
curl -s -X POST http://localhost:5080/api/v1/reports/<report-id>/submit \
  -H "Authorization: Bearer <technician-token>" -H "Content-Type: application/json" \
  -d '{"evidenceMediaIds":["<media-id>"],"note":"Tested with two laptops","rowVersion":"<version>"}'
```

Expect `409 stale_row` for a reused `rowVersion`, `422 validation_failed` for foreign
or missing evidence and invalid minutes, and no change to the student list or admin
queue. The 14-item checklist is in `docs/testing-and-pilot.md` §5.2.

## 6. Tests

```bash
dotnet test UniFix.slnx
cd web && npm run build && npm run lint
cd mobile && flutter analyze --no-fatal-infos && flutter test
```

The integration tests connect to the running database via
`UNIFIX_TEST_CONNECTION` (default `Host=localhost;Port=55432;Database=unifix;…`).
They assert cross-tenant FK rejection, append-only `report_history`, and the seeded
second tenant/SuperAdmin. Stop `UniFix.Api` before rebuilding to avoid locked DLLs.

With the API running and the database seeded, the Week 6 end-to-end smoke lives in the
repository and creates/deletes its own report:

```powershell
pwsh -File scripts/week6_verification_smoke.ps1
# Windows PowerShell instead of PowerShell 7:
# powershell -File scripts\week6_verification_smoke.ps1
```

See `scripts/README.md` for environment overrides (API base, database, seed password).
`.github/workflows/ci.yml` runs the unit, integration, web and mobile checks on every
push and pull request; smoke scripts run against staging before a demo or pilot release.

## Notes

- `Jwt:Key` in `appsettings.json` is a development placeholder. Replace it via the
  `Jwt__Key` environment variable before any shared deployment.
- `Identity` settings control lockout (5 failures / 15 minutes), reset expiry
  (60 minutes), self-registration and the dev-only token response. Override with
  `Identity__MaxFailedLogins`, `Identity__LockoutMinutes`,
  `Identity__ReturnResetTokenInResponse`, etc.
- Processed uploaded images are stored in Postgres `media_content`. `Media__SigningKey`
  is a development placeholder - override it with a random 32+ character value
  before any shared deployment, and note that rotating it invalidates all
  outstanding photo links. Optional `FileMediaStorage` local-disk rollback uses
  `Media__RootPath` only when registered instead of `DbMediaStorage`.
- `SixLabors.ImageSharp` 4.1.4 is a direct dependency of `UniFix.Infrastructure`, so
  Release builds require a Six Labors licence key. Open-source/source-available
  projects can request a free assembly-scoped community key for assembly name
  `UniFix.Infrastructure` at <https://licensing.sixlabors.com/>. Supply the full key
  through `SIXLABORS_LICENSE_KEY` (or a private `sixlabors.lic` beside the project);
  Debug builds continue with a warning when no key is present. Downgrading to
  ImageSharp 3.1.12 avoids the key check but carries published high-severity
  advisories, so it is not used here.
- The seeded password hash uses PostgreSQL `pgcrypto` bcrypt, which `BCrypt.Net`
  verifies directly.
