# ConfCircle API Gateway

The single public HTTP entry point for the Flutter client. The gateway owns no
data, has no database/Prisma dependency, and contains no domain business logic.

## Routing

Every `/api/v1/<domain>/**` request is proxied to exactly one configured
service. Unknown domains return `404`; there is no open proxy destination.

| Public path | Owning service |
| --- | --- |
| `/api/v1/auth/*` | Identity |
| `/api/v1/users/*` | Identity |
| `/api/v1/guest/*` | Identity |
| `/api/v1/topics/*` | Content |
| `/api/v1/questions/*` | Content |
| `/api/v1/resources/*` | Content |
| `/api/v1/quicktips/*` | Content |
| `/api/v1/assessments/*` | Assessment |
| `/api/v1/progress/*` | Progress |
| `/api/v1/dashboard/*` | Progress |

Method, query string, body, status and safe response headers are preserved.
`/api/v1` is stripped before forwarding (for example
`/api/v1/auth/login` → `<IDENTITY_SERVICE_URL>/auth/login`).

The legacy in-memory demo controllers under `/v1/*` are kept for local UI work.
They are mounted only when `ENABLE_DEV_MOCKS=true` (default outside production)
and are excluded from production.

## Authentication

- Access tokens issued by the identity service are verified at the edge with
  `@nestjs/jwt` (`HS*` shared secret or `RS*`/`ES*` public key).
- Signature, expiration, and optional issuer/audience are validated. The
  gateway never issues or refreshes tokens.
- Public: `POST /api/v1/auth/{login,register,refresh}` and `/api/v1/guest/*`.
- Optional auth: `GET` requests under `/api/v1/{topics,questions,resources,assessments}`.
  A token that is present must still be valid.
- All other `/api/v1/**` routes require a valid bearer token.

Verified identity is forwarded as trusted headers:

```
x-authenticated-user-id
x-authenticated-user-role
x-authenticated-user-email
x-authenticated-user-guest
```

All inbound `x-authenticated-*`, `x-user-*`, `x-internal-*`, `x-gateway-*` and
`x-forwarded-*` headers are discarded before forwarding. Downstream services
must only trust these headers when the request comes from the gateway.

## Correlation IDs

A valid inbound `x-request-id` (`[A-Za-z0-9._:-]{8,128}`) is reused; otherwise a
UUID is generated. It is echoed in the response, forwarded downstream, and
included in error envelopes.

## Errors

All failures use a consistent envelope:

```json
{
  "statusCode": 502,
  "message": "Downstream service unavailable",
  "error": "Bad Gateway",
  "code": "BAD_GATEWAY",
  "correlationId": "...",
  "requestId": "...",
  "timestamp": "2026-01-01T00:00:00.000Z"
}
```

Downstream 4xx/5xx statuses and safe messages are preserved. Connection
failures become `502`, timeouts become `504`. Stack traces, tokens and internal
service addresses are never returned.

## Rate limiting

- General API budget: `RATE_LIMIT_MAX` per `RATE_LIMIT_TTL` ms.
- Stricter credential/guest budget: `AUTH_RATE_LIMIT_MAX` per
  `AUTH_RATE_LIMIT_TTL` ms on login, register, refresh and guest endpoints.
- Exceeding either returns `429`.
- The built-in store is in-memory and single-instance. Only
  `RATE_LIMIT_STORAGE=memory` is currently accepted; `redis` fails fast instead
  of silently falling back. The gateway logs a production warning when using
  memory. Add a shared `ThrottlerStorage` before running multiple replicas.

## Health and docs

- `GET /health` — process liveness.
- `GET /health/ready` — probes each configured downstream `/health` with a
  short timeout (`200` when all are up, `503` otherwise). Internal URLs are not
  included in the response.
- `GET /docs` — Swagger UI with bearer authentication.

## Environment

See `backend/.env.example`. Gateway-relevant variables:

```
PORT=3000
NODE_ENV=development
IDENTITY_SERVICE_URL=http://localhost:3001
CONTENT_SERVICE_URL=http://localhost:3002
ASSESSMENT_SERVICE_URL=http://localhost:3003
PROGRESS_SERVICE_URL=http://localhost:3004
REQUEST_TIMEOUT_MS=10000
REQUEST_BODY_LIMIT=1mb
JWT_SECRET=...
JWT_PUBLIC_KEY=
JWT_ALGORITHM=HS256
JWT_ISSUER=
JWT_AUDIENCE=
CORS_ORIGINS=http://localhost:5000,http://localhost:5173
CORS_CREDENTIALS=false
RATE_LIMIT_STORAGE=memory
RATE_LIMIT_TTL=60000
RATE_LIMIT_MAX=120
AUTH_RATE_LIMIT_TTL=60000
AUTH_RATE_LIMIT_MAX=10
TRUST_PROXY=false
ENABLE_DEV_MOCKS=true
```

`RABBITMQ_URL` is optional and only used by the existing messaging
foundation; request proxying does not use RabbitMQ or Redis.

## Local commands

```bash
cd backend
pnpm install --frozen-lockfile
pnpm --filter @conficircle/api-gateway build
pnpm --filter @conficircle/api-gateway test
pnpm --filter @conficircle/api-gateway test:e2e
pnpm --filter @conficircle/api-gateway start
```

## Known limitation: downstream domain routes

At the time of implementation the Identity, Content, Assessment and Progress
services expose only `GET /health`. They do not yet implement the domain routes
listed above. The gateway proxy is complete and tested against mocked upstreams,
but real calls such as `/api/v1/topics` will return the downstream `404` until
those services publish their contracts. The gateway must not invent those
routes; they need to be implemented in the owning services.
