# UniFix mobile app

Flutter client for students reporting campus facilities issues. One codebase with
role-aware screens: students submit, track and rate reports; technician builds use
the same API and status vocabulary.

## Run

```bash
flutter pub get
flutter run -d chrome
```

The default API is `https://unifix-api-58jc.onrender.com/api/v1` for all platforms,
including `flutter build apk --release`. The first request after an idle period
can take longer while the service starts.

To use a development server, pass `--dart-define=API_BASE_URL=http://localhost:5080/api/v1`
on the web or `--dart-define=API_BASE_URL=http://10.0.2.2:5080/api/v1` on the
Android emulator. Sign in again after switching servers.

QR scanning needs a device or emulator with a camera. On web/desktop use the manual
code entry field; seeded demo codes are listed in `RUNNING.md` at the repository root.

## What is implemented

- Sign in with token refresh, session restore and forced sign-out on failed refresh.
- Home overview, report list with All/Open/Resolved filters, report detail with
  status timeline, photos and due-date/SLA display.
- Report submission from a building/room picker or a scanned QR token, with an
  `Idempotency-Key` generated once per draft and reused after a restart.
- Local draft (text, selections and up to five photos) so an interrupted form can be
  resumed; the draft is cleared only after a successful submission.
- Non-blocking duplicate warning when an open report already exists at the same room
  and category.
- Facility lookup from a scanned or manually entered QR token.
- Five-star feedback with an optional comment, available to the reporter once a
  report reaches `Resolved`.

Open statuses are sent to the API as a comma-separated `status` filter. Raw API
enum values are never rendered: `lib/core/utils/status_labels.dart` owns the labels
and explanatory copy shown to users.

## Checks

```bash
flutter analyze
flutter test
```
