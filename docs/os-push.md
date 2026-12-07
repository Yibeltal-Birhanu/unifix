# OS push notifications (FCM) for mobile

UniFix already has a persistent **in-app inbox**. OS push is an optional second
channel; it does not replace `notifications`, and a push outage must not prevent
report updates or inbox reads.

**Implemented:** Firebase Cloud Messaging sender; `notification_outbox(channel='Push')`
worker; retry/backoff (5 attempts); per-user/device registration; tenant-checked
registration API; Flutter Android + iOS permission/token registration; foreground
OS notification; background FCM `notification` rendering; tap routing; invalid
FCM token removal (`Unregistered`, `SenderIdMismatch`); sign-out token removal.

**Platform status:** Android is the first verified path. Android Google Services
Gradle wiring applies only when `google-services.json` exists. iOS token
registration is implemented, but APNs + Firebase iOS + provisioning require
macOS + Apple/Firebase configuration. Web push is not included. Firebase is
**not** used for in-app-only deployments.

## What you must provide

You do **not** paste secrets into source control or chat.

1. **Firebase project** - Firebase Console → create/select project.
2. **Firebase Android app**
   - Package name: `com.unifix.unifix_mobile`
   - Download `google-services.json`.
   - Place at `mobile/android/app/google-services.json`. It is `.gitignore`d.
   - CI must inject it before `flutter build`, if building Android in CI.
3. **Firebase server service account**
   - Firebase Console → **Project settings** → **Service accounts**
   - **Generate new private key**; save JSON **outside** the repo.
   - Set API environment variable **`FIREBASE_SERVICE_ACCOUNT_JSON`** to the
     **raw JSON string**, not a filename. Do not commit it. On Render set it as
     a secret; `render.yaml` intentionally has no value.
   - Local PowerShell:
     ```powershell
     $env:FIREBASE_SERVICE_ACCOUNT_JSON = Get-Content `
       C:\secure\unifix-firebase-service-account.json -Raw
     ```
4. **Database migration** - `db/migrations/009_push_devices.sql`, plus
   `db/schema.sql`; `DatabaseInitializer` replays numbered migrations. Verify:
   ```sql
   select name, applied_at from schema_migrations where name = '009_push_devices.sql';
   ```
   Fresh installs already include `device_tokens`. Existing `notification_outbox`
   is reused; `notification` in-app rows are not retroactively pushed.
5. **Render / API redeploy** - push `main`, redeploy API + mobile build target,
   then restart. Check `/health/ready`.
6. **Android physical device** - grant **Notifications** permission. `POST_NOTIFICATIONS`
   is declared. Rebuild the APK with production `API_BASE_URL`; keep production
   release signing separate from Firebase.
   ```powershell
   cd mobile
   flutter build apk --release `
     --dart-define=API_BASE_URL=https://your-api.example.com/api/v1
   ```
   The previously built debug-signed APK does not contain Firebase Android
   configuration and must be rebuilt.

## iOS, if enabled

1. Register Firebase **Apple** app with matching `Runner` bundle id.
2. Add `GoogleService-Info.plist` to `mobile/ios/Runner`. It is `.gitignore`d.
3. Apple Developer → **Certificates, Identifiers & Profiles** → **Keys** →
   create **APNs Authentication Key** (`.p8`); note key id + team id.
4. Firebase Console → project settings → Cloud Messaging → Apple app → upload
   APNs key + key id + team id.
5. Xcode → Runner → **Signing & Capabilities** → **Push Notifications** +
   **Background Modes → Remote notifications**; valid provisioning profile.
6. Build/run on physical iPhone on macOS. APNs push cannot be verified on
   Windows or only on Simulator.

## API

Authenticated, university-scoped user:

```text
POST   /api/v1/devices/push-token
{ "token": "<FCM registration token>", "platform": "android" }  // ios|web

DELETE /api/v1/devices/push-token
{ "token": "<FCM registration token>" }
```

Flutter calls `PushNotifications.registerForCurrentUser()` after login and
`unregister()` before logout / session revocation. Registration uses FCM
`getToken()` + `onTokenRefresh`. Firebase Messaging v17 `register` /
`onRegistered` returns Firebase Installation ID (FID), not the FCM token this
Firebase Admin `Message.Token` implementation sends to. Registration token
values are tenant + user scoped; removing a token only removes current
user/tenant’s matching row.

## Message payload

```json
{
  "notification": { "title": "Report updated", "body": "WSU-..." },
  "data": {
    "notificationId": "uuid",
    "type": "StatusChanged",
    "reportId": "uuid-or-empty",
    "reportReference": "WSU-...-or-empty"
  }
}
```

Tap routing uses `reportId`; `/tasks/{id}` for technician-only users, otherwise
`/reports/{id}`. Inbox state refreshes. In-app notification titles/bodies are
created server-side; per-user Amharic/Wolita OS payloads need server-side
language-aware rendering + `users.preferred_language`, not just Flutter
`AppStrings`. Lock-screen privacy policy must decide whether title/body can
contain report details.

## Runtime states

`notification_outbox.status`:

- `Pending` - inbox row created; waiting for push delivery / no registered
  device / retry
- `Sent` - at least one registered device accepted FCM; per-device partial
  failures can remain in `last_error`
- `Abandoned` - invalid notification, invalid token, or retry limit
- `Failed` - reserved schema state; this implementation uses `Pending` retry +
  `Abandoned`, not `Failed`

Outbox is not silently acknowledged when Firebase isn't configured. In-app rows
still work. Retry uses exponential backoff (30s base, 300s cap, max 5 attempts).
This first implementation uses one API push worker and simple due queries; it
does **not** claim rows with `FOR UPDATE SKIP LOCKED`. Before scaling to
multiple API instances, add atomic claiming + idempotency and verify FCM
delivery semantics (FCM acceptance is not guaranteed device display).

## Verification

```powershell
dotnet test UniFix.slnx
cd mobile
flutter analyze --no-fatal-infos
flutter test
```

Automated tests cover outbox insertion, per-user + tenant recipients, FCM payload
fields, all-device + partial + invalid + transient outcomes, retry + retained
in-app row, no-token + unconfigured behavior, token register/remove authorization,
and Flutter no-op. Real FCM test requires `google-services.json`, service
account, `google-services` Gradle plugin, registered device + Firebase Console
test message or a triggered UniFix notification. Send only to test recipients;
don't broadcast to production users.

No FCM push sending from merely inserting an in-app notification is possible
until Firebase credentials are supplied and API + mobile app are rebuilt.
