# 05 — End-to-End Runbook & Verification

All commands assume working directory `Conficircle-/backend/`.

## 1. First-Time Local Setup

```bash
cd Conficircle-/backend

# 1. Enable pnpm 12 via Corepack
corepack enable

# 2. Create local env file (fix port/vhost mismatches per 02-local-infra-and-env.md)
cp .env.example .env
openssl rand -base64 48   # -> JWT_SECRET
openssl rand -base64 48   # -> JWT_REFRESH_SECRET

# 3. Install workspace dependencies
pnpm install

# 4. Build all shared packages and 5 apps
pnpm build
```

## 2. Start, Inspect, Stop & Reset Docker Infrastructure

```bash
# Start PostgreSQL, Redis, and RabbitMQ in background
pnpm infra:up          # docker compose up -d

# Check container status & health checks
docker compose ps

# Follow infrastructure logs
pnpm infra:logs

# Stop infrastructure (preserves volumes)
pnpm infra:down

# FULL RESET — stops containers AND wipes volumes (re-runs 01-init-databases.sh)
docker compose down -v && docker compose up -d
```

## 3. Verify Infrastructure Health

```bash
# PostgreSQL: readiness and 4 logical databases
docker exec conficircle-postgres pg_isready -U conficircle
docker exec conficircle-postgres psql -U conficircle -d identity_db -c "\l"

# Redis: PONG
docker exec conficircle-redis redis-cli ping

# RabbitMQ: broker ping (Management UI at http://127.0.0.1:15690)
docker exec conficircle-rabbitmq rabbitmq-diagnostics -q ping
```

## 4. Content Service Migrations, Seeding & DB Verification

```bash
# Generate Prisma Client
pnpm --filter @conficircle/content-service prisma:generate

# Apply migrations to content_db (requires CONTENT_DATABASE_URL in .env)
dotenv -e .env -- pnpm --filter @conficircle/content-service prisma:migrate:deploy

# Build seed.ts & verify.ts (included in content-service build)
pnpm build:content

# Seed workbook JSON idempotently into content_db
dotenv -e .env -- pnpm --filter @conficircle/content-service db:seed

# Verify row counts and referential integrity
dotenv -e .env -- pnpm --filter @conficircle/content-service db:verify
```

> **Other Services:** Do **not** run `prisma migrate` on `identity-service`, `assessment-service`, or `progress-service` until their draft schemas are approved against the authoritative DBML. Validate all 4 schemas with:
> ```bash
> pnpm prisma:validate
> ```

## 5. Start All Backend Services

**Option A — All 5 services in parallel (recommended for local testing):**
```bash
./scripts/dev.sh
```
*(Starts `api-gateway:3000`, `identity-service:3001`, `content-service:3002`, `assessment-service:3003`, `progress-service:3004` using `.env`.)*

**Option B — Individual services:**
```bash
PORT=3000 dotenv -e .env -- pnpm --filter @conficircle/api-gateway start
PORT=3001 dotenv -e .env -- pnpm --filter @conficircle/identity-service start
PORT=3002 DATA_SOURCE=database dotenv -e .env -- pnpm --filter @conficircle/content-service start
PORT=3003 dotenv -e .env -- pnpm --filter @conficircle/assessment-service start
PORT=3004 dotenv -e .env -- pnpm --filter @conficircle/progress-service start
```

## 6. Smoke-Test Live Endpoints

```bash
# API Gateway liveness & readiness
curl -i http://127.0.0.1:3000/health
curl -i http://127.0.0.1:3000/health/ready

# Content Service directly (Swagger UI at http://127.0.0.1:3002/api/docs)
curl -s http://127.0.0.1:3002/health
curl -s http://127.0.0.1:3002/life-areas

# Walkthrough via API Gateway (Swagger UI at http://127.0.0.1:3000/docs)
curl -s http://127.0.0.1:3000/api/v1/life-areas
curl -s http://127.0.0.1:3000/api/v1/problems/P002/goals
curl -s http://127.0.0.1:3000/api/v1/problem-goals/L4G-P002-01/questions
```

## 7. Build, Schema Validation & Automated Tests

```bash
# Full verification pipeline (workspace list -> build -> prisma:validate -> tests)
./scripts/verify.sh

# Individual test runs
pnpm test
pnpm --filter @conficircle/api-gateway test
pnpm --filter @conficircle/content-service test
```

> **Linting / Formatting Gap:** Neither ESLint nor Prettier is configured in `package.json` or any app `package.json`. Type safety is enforced via `tsc` with `"strict": true` in `tsconfig.base.json`.