# 06 — Security, Code Bugs, Troubleshooting & Tech Debt

## Security & Network Posture

- **Loopback-Only Infrastructure:** `docker-compose.yml` binds Postgres, Redis, and RabbitMQ strictly to `127.0.0.1`. Never change these to `0.0.0.0` on developer or shared hosts.
- **No Hardcoded Credentials:** `docker-compose.yml` uses `${POSTGRES_PASSWORD:?...}` and `${RABBITMQ_PASSWORD:?...}` so Compose fails fast if `.env` is missing. `.gitignore` excludes `.env`.
- **Production JWT Enforcement:** `api-gateway` refuses to boot in `NODE_ENV=production` if `JWT_SECRET` (HMAC) or `JWT_PUBLIC_KEY` (`RS*`/`ES*`) is missing, and warns in development if the fallback secret is active.
- **Gateway Edge Hardening (`apps/api-gateway/src/bootstrap.ts`):**
  - Rejects encoded path traversal (`%2e`, `%2f`, `%5c`) with `400` before Express normalization.
  - Disables `x-powered-by` and sets `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`.
  - Enforces explicit body size limits (`REQUEST_BODY_LIMIT`, default `1mb`) and upstream timeouts (`REQUEST_TIMEOUT_MS`, default `10000`).
  - Strips client-supplied `x-authenticated-*`, `x-user-*`, `x-internal-*`, `x-gateway-*`, and `x-forwarded-*` headers before proxying.

## Critical Code Bugs & Infrastructure Gaps

1. **CRITICAL (P0) — Logger Redaction Inverted (`packages/logger/src/index.ts:42`):**
   ```ts
   // CURRENT (BUGGY): replaces the KEY with "[REDACTED]" and logs the secret VALUE
   out[REDACTED.has(key.toLowerCase()) ? "[REDACTED]" : key] = value;

   // REQUIRED FIX: keep the key and redact the value (and recurse into nested objects)
   out[key] = REDACTED.has(key.toLowerCase()) ? "[REDACTED]" : value;
   ```
   Fix before logging any request/auth metadata in shared or production environments.
2. **Reliability (P1) — RabbitMQ Retry / DLQ Loop (`apps/*/src/messaging/rabbitmq.service.ts`):**
   In `consume()`, failed messages with `attempt < maxRetries` call `this.channel?.nack(msg, false, true)`. Because AMQP requeueing redelivers the original payload unmodified, `envelope.attempt` never increments, causing an infinite requeue loop instead of dead-lettering after 3 attempts. Fix by republishing with `attempt` incremented (or using RabbitMQ `x-death` / quorum queue delivery limits) and `ack`ing the failed delivery.
3. **Observability Gap:** `infrastructure/monitoring/` does not exist (no Prometheus, OpenTelemetry, or Grafana). Correlation relies on `x-request-id` in structured JSON logs.
4. **Dockerfile Parity Gap:** `apps/content-service/Dockerfile` is a hardened 3-stage build (non-root `node` user, pruned prod deps, Prisma query engine staging, build-time `PrismaClient` verification). `apps/api-gateway/Dockerfile` and the other 3 services' Dockerfiles are minimal 2-stage builds running as `root` with dev dependencies copied into runtime.

## Common Failure Modes & Fixes

| Symptom | Root Cause | Fix |
| --- | --- | --- |
| `docker compose up -d` fails with `set POSTGRES_PASSWORD in backend/.env` | Missing `.env` or empty password variables | Copy `.env.example` to `.env` and populate `POSTGRES_PASSWORD` & `RABBITMQ_PASSWORD`. |
| Prisma / `db:seed` fails with `ECONNREFUSED 127.0.0.1:14332` or `5435` | Port mismatch between `POSTGRES_PORT` (`5435` in `.env.example`) and `*_DATABASE_URL` (`14332`) | Align `POSTGRES_PORT=14332` and all `*_DATABASE_URL` ports in `.env`, then recreate Postgres container. |
| RabbitMQ fails with `NOT_ALLOWED - vhost conficircle not found` | `.env.example` uses `/conficircle` vhost, but `docker-compose.yml` only creates default `/` | Remove `/conficircle` from `RABBITMQ_URL` or add `RABBITMQ_DEFAULT_VHOST: conficircle` in `docker-compose.yml` (volume reset required). |
| Gateway returns `502 Bad Gateway` on `/api/v1/*` | Downstream service not running on expected `*_SERVICE_URL` port | Start the owning service (or `./scripts/dev.sh`) and check `GET /health/ready`. |
| Gateway returns `404` on `/api/v1/auth/login` or `/api/v1/assessments` | Proxy works, but `identity-service` / `assessment-service` only expose `/health` | Expected until domain routes are implemented. |
| `content-service` starts with mock data instead of Postgres | `DATA_SOURCE` defaults to `mock` | Set `DATA_SOURCE=database` + `CONTENT_DATABASE_URL`, run `prisma:migrate:deploy` + `db:seed`. |
| Flutter Web CORS error calling Railway Content Service directly | `apps/content-service/src/main.ts` does not call `app.enableCors()` | Route Flutter Web through `api-gateway` (with `CORS_ORIGINS` set) or enable CORS on `content-service`. |
| `RATE_LIMIT_STORAGE=redis` fails open / logs socket errors | `.env` has `REDIS_URL=redis://localhost:6379` instead of `16379` | Update `REDIS_URL=redis://localhost:16379` to match `docker-compose.yml`. |

## Documentation Reconciliation Table (Doc Drift)

| Existing Document | Discrepancy vs. Actual Code | Action Needed |
| --- | --- | --- |
| `README.md` & `docs/database/setup.md` | Claim "No migrations yet" and list nonexistent `infrastructure/{redis,rabbitmq,monitoring}/` folders | Update to reflect `content-service` migration `20261220000000_init` and actual tree |
| `apps/api-gateway/README.md` | Claims `RATE_LIMIT_STORAGE=redis` fails fast and `content-service` only exposes `/health` | Update — Redis `ThrottlerStorage` and 18 walkthrough endpoints are implemented |
| `docs/api/problem-walkthrough.md` | Claims `DATA_SOURCE=database` fails explicitly | Update — `PrismaWalkthroughRepository` and `seed.ts` are implemented |
| `docs/database/workbook-mapping.md` | References type `9` for DBML image resources; says no seeding was run | Reconcile type `9` vs `11` (`IMAGE`) used in `prisma/seed.ts` |
| `docs/database/ownership-matrix.md` | Lists `user_profiles` in `identity_db` | Add `UserProfile` model to `identity-service/prisma/schema.prisma` or remove from matrix |
| `FOLDER-STRUCTURE.md` | Missing `redis-throttler.storage.ts`, `prisma-walkthrough.repository.ts`, `prisma/migrations`, `seed.ts`, `verify.ts`, `content-service-flutter-integration.md` | Refresh tree snapshot |
| `.env.example` | `POSTGRES_PORT=5435` vs `14332`; unprovisioned `/conficircle` vhost; stale DB-mode comment | Fix defaults and comments |
| `My docs/CLIENT-PROGRESS-REPORT.md` | Gitignored summary claims Identity/Assessment/Progress are "Ready / Mostly ready" (85%) and "one organised database" | Treat as non-technical stakeholder summary only |
| `Conficircle-/confcircle/` | Unlinked legacy single-API NestJS/Prisma 5 project at repo root | Confirm with tech lead and archive or delete |

## Prioritized Tech Debt Backlog

1. **P0 (Security):** Fix key/value inversion in `packages/logger/src/index.ts` redaction logic.
2. **P0 (Core Functionality):** Implement `identity-service` auth/session/guest endpoints so Flutter can authenticate via `api-gateway`.
3. **P1 (Data Integrity):** Obtain authoritative DBML + Excel workbook, reconcile `identity_db` / `assessment_db` / `progress_db` schemas, generate initial Prisma migrations.
4. **P1 (Reliability):** Fix `RabbitMQService.consume()` retry counter / DLQ routing and implement transactional `OutboxEvent` relay workers.
5. **P1 (Deployment):** Upgrade `api-gateway/Dockerfile` (and other service Dockerfiles) to match `content-service`'s hardened 3-stage non-root pattern; align `.env.example` ports and RabbitMQ vhost.
6. **P2 (Developer Experience):** Add ESLint + Prettier scripts to root `package.json`, standardize `*_DATABASE_URL` vs `DATABASE_URL` in `identity`/`assessment`/`progress` `config.ts`, and archive `Conficircle-/confcircle/`.