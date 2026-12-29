# 02 — Local Infrastructure & Environment Configuration

## Prerequisites

| Tool | Required Version | Notes |
| --- | --- | --- |
| **Node.js** | `>= 20` (Dockerfile uses `20.18.1`) | LTS required |
| **pnpm** | `12.16.1` (`packageManager` in root `package.json`) | Enable via `corepack enable` |
| **Docker + Compose v2** | Docker Engine + `docker compose` plugin | Runs PostgreSQL, Redis, RabbitMQ |
| **OpenSSL** | Any modern version | Generating JWT secrets (`openssl rand -base64 48`) |

## Docker Compose Topology (`docker-compose.yml`)

Compose project name: **`conficircle-backend`**  
Network: **`conficircle-internal`** (`bridge`, `internal: false`)  
Restart policy: **`unless-stopped`** on all services.

| Service | Container Name | Image | Host Binding (Loopback Only) | Container Port | Volume | Health Check |
| --- | --- | --- | --- | :---: | --- | --- |
| `postgres` | `conficircle-postgres` | `postgres:16.2-alpine` | `127.0.0.1:${POSTGRES_PORT:-14332}` | `5432` | `postgres-data` + `./infrastructure/postgres/init:/docker-entrypoint-initdb.d:ro` | `pg_isready -U ${POSTGRES_USER:-conficircle}` (10s interval, 5 retries, 10s start) |
| `redis` | `conficircle-redis` | `redis:7.2-alpine` (`--appendonly yes`) | `127.0.0.1:${REDIS_PORT:-16379}` | `6379` | `redis-data` | `redis-cli ping` (10s interval, 5 retries) |
| `rabbitmq` | `conficircle-rabbitmq` | `rabbitmq:3.13-management-alpine` | `127.0.0.1:${RABBITMQ_PORT:-56780}` (AMQP)<br/>`127.0.0.1:${RABBITMQ_MANAGEMENT_PORT:-15690}` (UI) | `5672`<br/>`15672` | `rabbitmq-data` | `rabbitmq-diagnostics -q ping` (15s interval, 5 retries, 20s start) |

> **Why Non-Standard Host Ports?** Defaults (`14332`, `16379`, `56780`, `15690`) avoid colliding with local services on standard ports (`5432`, `6379`, `5672`, `15672`). Container-internal ports remain standard.

## Database Init Script (`infrastructure/postgres/init/01-init-databases.sh`)

On **first container startup only** (when `postgres-data` volume is empty), PostgreSQL runs `01-init-databases.sh`:
- Connects using `POSTGRES_USER` and default `POSTGRES_DB=identity_db`.
- Creates `identity_db`, `content_db`, `assessment_db`, and `progress_db` if they do not exist.
- Runs `REVOKE ALL ON DATABASE <db> FROM PUBLIC;` on each database.

> **Gotcha:** If `postgres-data` already exists, Docker will **not** re-run `01-init-databases.sh`. To re-initialize from scratch, run `docker compose down -v && docker compose up -d`.

## Environment Variables & Known Drift (`.env` vs `.env.example`)

Copy `.env.example` to `.env` and fix the discrepancies below before starting services.

| Category | Variable(s) | Default / Example | Used By | Notes / Discrepancies |
| --- | --- | --- | --- | --- |
| **Postgres (Docker)** | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_PORT` | `conficircle`, *(required)*, `14332` | `docker-compose.yml` | **Mismatch:** `.env.example` sets `POSTGRES_PORT=5435` while `*_DATABASE_URL` and `docker-compose.yml` default to `14332`. Keep both aligned to `14332`. |
| **Redis (Docker)** | `REDIS_PORT`, `REDIS_URL` | `16379`, `redis://localhost:16379` | `docker-compose.yml`, `api-gateway` | **Local `.env` mismatch:** Local `.env` had `REDIS_URL=redis://localhost:6379` — must be `16379` to reach Docker Redis. |
| **RabbitMQ (Docker)** | `RABBITMQ_USER`, `RABBITMQ_PASSWORD`, `RABBITMQ_PORT`, `RABBITMQ_MANAGEMENT_PORT`, `RABBITMQ_URL` | `conficircle`, *(required)*, `56780`, `15690` | `docker-compose.yml`, all 5 apps | **Vhost mismatch:** `.env.example` sets `/conficircle` vhost, but `docker-compose.yml` does **not** create it. Remove `/conficircle` (use default `/`) or add `RABBITMQ_DEFAULT_VHOST: conficircle` to `docker-compose.yml`. |
| **Per-Service DB URLs** | `IDENTITY_DATABASE_URL`, `CONTENT_DATABASE_URL`, `ASSESSMENT_DATABASE_URL`, `PROGRESS_DATABASE_URL` | `postgresql://...@localhost:14332/<service>_db?schema=public` | Prisma schemas + `content-service` | **Config mismatch:** `identity`, `assessment`, and `progress` `src/config/config.ts` read `env.DATABASE_URL` while their Prisma schemas read `*_DATABASE_URL`. `content-service` supports `CONTENT_DATABASE_URL ?? DATABASE_URL`. |
| **Gateway Upstream URLs** | `IDENTITY_SERVICE_URL`, `CONTENT_SERVICE_URL`, `ASSESSMENT_SERVICE_URL`, `PROGRESS_SERVICE_URL` | `http://localhost:3001` .. `3004` | `api-gateway` | Must be `http(s)` without embedded credentials (`user:pass@` is rejected). |
| **Gateway Auth** | `JWT_SECRET`, `JWT_PUBLIC_KEY`, `JWT_ALGORITHM`, `JWT_ISSUER`, `JWT_AUDIENCE` | `HS256`; dev fallback in non-prod | `api-gateway` | In `NODE_ENV=production`, `JWT_SECRET` (for `HS*`) or `JWT_PUBLIC_KEY` (for `RS*`/`ES*`) is strictly required. |
| **Gateway Rate Limiting** | `RATE_LIMIT_STORAGE`, `RATE_LIMIT_PREFIX`, `RATE_LIMIT_FAIL_OPEN`, `RATE_LIMIT_TTL`, `RATE_LIMIT_MAX`, `AUTH_RATE_LIMIT_TTL`, `AUTH_RATE_LIMIT_MAX` | `memory`, `conficircle:rl`, `true`, `60000`, `120`, `60000`, `10` | `api-gateway` | Supports `memory` or `redis`. When `redis`, `REDIS_URL` is validated at startup. |
| **Gateway HTTP / CORS** | `PORT`, `REQUEST_TIMEOUT_MS`, `REQUEST_BODY_LIMIT`, `CORS_ORIGINS`, `CORS_CREDENTIALS`, `TRUST_PROXY`, `ENABLE_DEV_MOCKS` | `3000`, `10000`, `1mb`, localhost origins, `false`, `false`, `true` (dev) | `api-gateway` | Set `ENABLE_DEV_MOCKS=false` in production; set `TRUST_PROXY=1` behind a single reverse proxy/load balancer. |
| **Content Service** | `DATA_SOURCE`, `SERVICE_NAME`, `REQUIRE_AUTH` | `mock`, `conficircle.content-service`, `false` | `content-service` | Set `DATA_SOURCE=database` to query PostgreSQL via Prisma instead of workbook JSON files. |