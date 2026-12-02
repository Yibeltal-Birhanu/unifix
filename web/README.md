# UniFix admin dashboard

React 19 + TypeScript + Vite admin console for the UniFix campus operations
platform. This is the week 1 walking skeleton: authentication, the app shell,
the report queue, report detail, facilities and buildings.

## Run

```bash
npm install
cp .env.example .env    # optional; the default base URL is used otherwise
npm run dev
```

The API is expected at `http://localhost:5080/api/v1`. Override it with
`VITE_API_BASE_URL` in `.env`.

## Scripts

| Script | Purpose |
|---|---|
| `npm run dev` | Vite dev server |
| `npm run build` | Type-check (`tsc -b`) and production build |
| `npm run lint` | oxlint |
| `npm run preview` | Preview the production build |

## Structure

```
src/
  components/     small hand-built UI primitives, icons, app shell
  features/       one folder per screen (auth, dashboard, reports, facilities, buildings)
  lib/            API client, auth/session, types, formatting, status vocabulary
```

Server state lives in TanStack Query; filter state for the report queue lives in
the URL. Status labels are centralised in `src/lib/status.ts` and no raw API
enum is rendered.

## Prototype notes

- Tokens are kept in `localStorage`. A production build should move the refresh
  token to an HttpOnly cookie.
- The dashboard KPIs other than "Submitted" are approximate: they are counted
  from the 100 most recent reports.
- The overdue filter is sent as `overdueOnly=true`, matching the API contract.
