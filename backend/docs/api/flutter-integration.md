# API Integration Guide for Flutter (Phase 9)

## Where to point the app

- Base URL (dev): `http://<host>:3000` — the API gateway only.
- Swagger: `http://localhost:3000/docs`.
- Every response carries `x-request-id`; include it in bug reports.

## API Gateway routes

| Prefix | Service | Purpose |
| --- | --- | --- |
| `/api/v1/auth/**`, `/api/v1/users/**`, `/api/v1/guest/**` | identity | registration, login, guest sessions, conversion |
| `/api/v1/topics/**`, `/questions/**`, `/resources/**`, `/life-areas/**`, `/need-dimensions/**`, `/problem-areas/**`, `/problems/**`, `/goals/**`, `/problem-goals/**`, `/action-plans/**`, `/quicktips/**` | content | existing content plus the mock problem walkthrough |
| `/api/v1/assessments/**` | assessment | assessments, attempts, responses (server scoring only) |
| `/api/v1/progress/**`, `/api/v1/dashboard/**` | progress | activity history, video progress, dashboard reports |

The API Gateway proxies each listed domain to its owning service. The
problem-walkthrough routes currently serve read-only workbook mock data;
see [problem-walkthrough.md](./problem-walkthrough.md) for endpoint details
and data limitations.

## Auth (to be implemented)

- `Authorization: Bearer <accessToken>` for protected endpoints.
- Access tokens are short-lived (`JWT_ACCESS_TTL`, default 900s);
  refresh via the identity service with the rotated refresh token.
- Roles: `user`, `admin` — checked server-side; never trust
  client-supplied identity.
- Guests: use the guest session endpoints; server tracks quota.

## Endpoint naming rules for the mobile team

- Correct answers / scoring internals are NEVER returned.
- Content selects may differ per request (shuffle = server side).
- Progress writes should be idempotent-friendly (send video position,
  duration; server computes completion).
