# ConfiCircle Backend — Handover Index & Status

> **Document Purpose:** Entry point, verified implementation status, and handover sign-off for incoming backend developers, DevOps engineers, and tech leads taking ownership of the ConfiCircle backend.  
> **Workspace Path:** `Conficircle-/backend/` (Git branch inspected: `Bikram_dev_new`, HEAD `852cabc`)  
> **Last Reconciled Against Codebase:** December 2026  
> **Path Convention:** All backend paths in this documentation pack are relative to `Conficircle-/backend/` unless stated otherwise.

## Documentation Map

| File | Scope |
| --- | --- |
| [`00-index-and-status.md`](./00-index-and-status.md) | Executive summary, verified maturity matrix, handover checklist, sign-off |
| [`01-architecture-and-routing.md`](./01-architecture-and-routing.md) | Monorepo layout, system diagram, gateway `/api/v1/**` routing, auth & header rules |
| [`02-local-infra-and-env.md`](./02-local-infra-and-env.md) | Docker Compose topology, Postgres init script, `.env` vs `.env.example` reconciliation |
| [`03-services-and-contracts.md`](./03-services-and-contracts.md) | `api-gateway`, `content-service`, scaffolded services, shared packages, Flutter integration |
| [`04-database-and-seeding.md`](./04-database-and-seeding.md) | 4-DB ownership, `content_db` workbook seeder/verifier, schema & external artifact gaps |
| [`05-runbook-and-verification.md`](./05-runbook-and-verification.md) | Local setup, Docker commands, migrations/seeding, smoke tests, automated verification |
| [`06-security-bugs-and-tech-debt.md`](./06-security-bugs-and-tech-debt.md) | Security notes, critical code bugs, common failures, doc-drift table, P0/P1/P2 backlog |

---

## Executive Summary

The ConfiCircle backend is a **NestJS 10 + TypeScript 5.6 microservices monorepo** managed with **pnpm 12 workspaces**, backed by **PostgreSQL 16**, **Redis 7**, and **RabbitMQ 3.13**. It provides the API layer, content delivery, authentication/session management, server-side assessment scoring, and user progress tracking for the ConfiCircle Flutter mobile/web application.

It follows a **database-per-service** pattern behind a stateless **API Gateway**:
- **`api-gateway` (`:3000`)** — Single public entry point (`/api/v1/**`), edge JWT verification, Redis/in-memory rate limiting, CORS, correlation IDs, security headers, health/readiness probes, Swagger (`/docs`).
- **`content-service` (`:3002`)** — 4-level problem walkthrough taxonomy (`Level 1 Life Area` -> `Level 2 Need Dimension` -> `Level 3 Problem Area` -> `Level 4 Problem`), goals, public scenario questions (no answer keys), resources, action plan templates. Supports mock JSON (`DATA_SOURCE=mock`) and PostgreSQL/Prisma (`DATA_SOURCE=database`).
- **`identity-service` (`:3001`)** — User accounts, credentials, refresh token rotation, guest sessions (`identity_db`).
- **`assessment-service` (`:3003`)** — Assessments, attempts, responses, server-side scoring (`assessment_db`).
- **`progress-service` (`:3004`)** — Video/topic progress, activity events, daily stats, user walkthrough state (`progress_db`).

---

## Current Maturity & Active Services

> **Handover Reality Check:** Older documents in `docs/` (and the gitignored `My docs/CLIENT-PROGRESS-REPORT.md`) either predate recent features or overstate domain service completion. The table below reflects the **verified state of the actual source code**.

| Service / Component | Port (Dev) | Implementation Status | Persistence Status | Live / Deployed Notes |
| --- | :---: | --- | --- | --- |
| **`api-gateway`** | `3000` | **Implemented & tested** (proxy, JWT verify, Redis & memory rate limiting, Swagger `/docs`, `/health`, `/health/ready`, plus `/v1/*` dev mock controllers) | Stateless (no DB; optional Redis for rate limiting) | Ready for deployment; not yet fronted for Flutter mobile |
| **`content-service`** | `3002` | **Implemented & tested** (18 read-only walkthrough `GET` endpoints, Swagger `/api/docs`, `/health`, `mock` & `database` repositories) | **Migrated & seedable** (`content_db`, migration `20261220000000_init`, `prisma/seed.ts`, `prisma/verify.ts`) | Deployed standalone on Railway (`https://conficircle-production.up.railway.app`) with production 3-stage Dockerfile |
| **`identity-service`** | `3001` | **Scaffold only** (`GET /health`, RabbitMQ client, stub `JwtAuthGuard`; no auth/user/guest controllers yet) | Draft `prisma/schema.prisma` only (no migrations) | Not deployed |
| **`assessment-service`** | `3003` | **Scaffold only** (`GET /health`, RabbitMQ client, stub `JwtAuthGuard`; no assessment/scoring controllers yet) | Draft `prisma/schema.prisma` only (no migrations) | Not deployed |
| **`progress-service`** | `3004` | **Scaffold only** (`GET /health`, RabbitMQ client, stub `JwtAuthGuard`; no progress/dashboard controllers yet) | Draft `prisma/schema.prisma` only (no migrations) | Not deployed |
| **Local Infra (`docker-compose.yml`)** | `14332`, `16379`, `56780`, `15690` | **Working** (Postgres 16.2, Redis 7.2 AOF, RabbitMQ 3.13 Management) | Named Docker volumes + 4-DB init script | Loopback-only (`127.0.0.1`) |

---

## Top Open Handover Items

1. **Implement domain controllers & Prisma repositories** in `identity-service`, `assessment-service`, and `progress-service` (currently only `/health` is exposed).
2. **Reconcile and approve DBML / Excel master data artifacts** (`ConfiCircle_Database_Model.xlsx`, `*.dbml`, `generate_dml-v2.py` — none currently committed in this workspace) before migrating `identity_db`, `assessment_db`, and `progress_db`.
3. **Fix two concrete code bugs** (see [`06-security-bugs-and-tech-debt.md`](./06-security-bugs-and-tech-debt.md)):
   - `packages/logger/src/index.ts` redacts the **key name** instead of the **value**.
   - `RabbitMQService.consume()` requeues via `nack(..., true)` without incrementing `envelope.attempt`, preventing `maxRetries` / DLQ routing.
4. **Fix local environment drift** in `.env.example` and `.env` (see [`02-local-infra-and-env.md`](./02-local-infra-and-env.md)).
5. **Upload real media assets** for `content-service` (video/tool/thumbnail URLs are `null`; `IMG-*` action plan images are `status=0` placeholders).

---

## Verified Asset Inventory

| Asset | Location | Status |
| --- | --- | --- |
| Docker Compose Stack | `docker-compose.yml` | Verified working (loopback-only, healthchecks, volumes) |
| Postgres 4-DB Init Script | `infrastructure/postgres/init/01-init-databases.sh` | Verified (creates 4 DBs, revokes `PUBLIC`) |
| API Gateway | `apps/api-gateway/` | Verified implemented (proxy, JWT verify, memory+Redis throttle, Swagger `/docs`, 5 e2e specs) |
| Content Service | `apps/content-service/` | Verified implemented (18 walkthrough GETs, mock+Prisma modes, Swagger `/api/docs`, migration + seed + verify, 3-stage Dockerfile) |
| Identity / Assessment / Progress | `apps/{identity,assessment,progress}-service/` | Verified scaffold-only (`/health`, draft Prisma schemas, stub guards) |
| Shared Packages | `packages/{configuration,contracts,event-schemas,logger}/` | Verified (`logger` has redaction bug) |
| Dev & Verify Scripts | `scripts/{dev.sh,verify.sh}` | Verified |
| Workbook JSON Snapshots | `apps/content-service/src/mock-data/workbook/*.json` | Verified (7 JSON files, 84 total rows) |
| Master Excel / DBML / Python DML | *(External — not in workspace)* | **MISSING** (`ConfiCircle_Database_Model.xlsx`, `*.dbml`, `generate_dml-v2.py`) |

---

## Environment & Access Handover Checklist

- [ ] Transfer Git repository permissions (`Conficircle-`, branch `Bikram_dev_new` -> merge strategy into `main`).
- [ ] Transfer **Railway** project access for `conficircle-production.up.railway.app` (env vars, PostgreSQL connection string, deployment logs).
- [ ] Hand over external master data artifacts: `ConfiCircle_Database_Model.xlsx`, authoritative `.dbml` files, and `generate_dml-v2.py` (commit to a versioned `docs/database/` or `data/` location if approved).
- [ ] Transfer secret management / production values for `JWT_SECRET`, `JWT_REFRESH_SECRET`, `POSTGRES_PASSWORD`, `RABBITMQ_PASSWORD`, and `REDIS_URL` (out-of-band via password manager — never via Git).
- [ ] Confirm media storage / CDN plan (S3, Cloudflare R2, etc.) for replacing `null` video/tool URLs and `IMG-*` placeholder codes.

## Owner Sign-Off

| Role | Name | Date | Signature / Approval |
| --- | --- | --- | --- |
| **Outgoing Backend Owner** | *(TBD)* | `YYYY-MM-DD` | |
| **Incoming Backend Owner** | *(TBD)* | `YYYY-MM-DD` | |
| **Tech Lead / Reviewer** | *(TBD)* | `YYYY-MM-DD` | |