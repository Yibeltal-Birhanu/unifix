# API smoke scripts

These scripts exercise a **running** UniFix API against a **seeded** database. They are
release gates, not unit tests: each one creates its own data, asserts the HTTP contract
and the database history rows, then deletes only what it created.

| Script | Covers |
|---|---|
| `week6_verification_smoke.ps1` | Admin verification queue, resolve / return-to-work, `rowVersion` guards, history rows, and the approved-fix → student feedback loop |

## Prerequisites

- API reachable at `http://localhost:5080` (see `RUNNING.md`).
- Database seeded with `db/schema.sql` + `db/seed.sql`.
- `psql` available. On this machine the repo-local copy at
  `.tools/pgsql/bin/psql.exe` is used automatically; elsewhere put `psql` on `PATH`.
- PowerShell 7+ (`pwsh`) or Windows PowerShell (`powershell`).

## Week 6 verification smoke

```powershell
pwsh -File scripts/week6_verification_smoke.ps1
# Windows PowerShell instead of PowerShell 7:
# powershell -File scripts\week6_verification_smoke.ps1
```

Defaults match the local development stack (API on port 5080, Postgres on 55432,
`postgres/postgres`, seed password `Passw0rd!`). Override them for another environment:

```powershell
pwsh -File scripts/week6_verification_smoke.ps1 `
  -ApiBase http://staging.example/api/v1 `
  -DbHost db.example -DbPort 5432 -DbUser postgres -DbName unifix `
  -DbPassword $env:UNIFIX_DB_PASSWORD
```

The script needs write access to the database to assert `report_history` and to remove
its own test report, so point it at a disposable/staging database — never production.

Expected output ends with:

```text
WEEK 6 VERIFICATION SMOKE: ALL CHECKS PASSED
```

A failed assertion prints the expected/actual HTTP status and response body, exits
non-zero, and still removes the report it created.

## CI

`.github/workflows/ci.yml` runs the unit, integration, web and mobile checks on every
push and pull request. Smoke scripts are not part of CI because they need a deployed API
and seeded database; run them against staging before a demo or a pilot release.
