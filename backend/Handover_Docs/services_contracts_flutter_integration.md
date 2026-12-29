# 03 — Services, APIs, Shared Packages & Flutter Integration

## 1. API Gateway (`@conficircle/api-gateway`)

- **Entry points:** `apps/api-gateway/src/main.ts` -> `bootstrap.ts` (`configureApp`) -> `app.module.ts`
- **Config:** `apps/api-gateway/src/config/config.ts` (`loadConfig()`)
- **Swagger UI:** `GET /docs` (Bearer JWT auth configured)
- **Health Endpoints:**
  - `GET /health` — Process liveness (`200 OK`, throttler skipped).
  - `GET /health/ready` — Probes `GET /health` on all 4 downstream services with a 2s timeout (`200 OK` if all up, `503 Service Unavailable` with per-service status & `latencyMs` if degraded; never leaks internal URLs).
- **Legacy Dev Mock Modules (`/v1/*`):** When `ENABLE_DEV_MOCKS=true` (default outside production), `AppModule` mounts 9 in-memory demo modules under `/v1/*` (`auth`, `guest`, `quicktips`, `discovery`, `questions`, `problem-profile`, `content`, `assessment`, `progress`). These bypass `JwtAuthGuard` (which only guards `/api/v1/**`) and **must be disabled in production**.

*(See [`01-architecture-and-routing.md`](./01-architecture-and-routing.md) for the `/api/v1/**` routing table and auth/header rules.)*

---

## 2. Content Service (`@conficircle/content-service`)

- **Entry points:** `apps/content-service/src/main.ts` -> `app.module.ts` -> `WalkthroughModule`
- **Config:** `apps/content-service/src/config/config.ts` (`DATA_SOURCE=mock|database`, `CONTENT_DATABASE_URL ?? DATABASE_URL`)
- **Swagger UI:** `GET /api/docs`
- **Health Endpoint:** `GET /health` -> `{ status: "ok", service: "conficircle.content-service", version: "0.1.0", timestamp }`
- **Repository Switching (`src/modules/walkthrough/walkthrough.module.ts`):**
  - `DATA_SOURCE=mock` (default) -> `MockWalkthroughRepository` reading `src/mock-data/workbook/*.json`.
  - `DATA_SOURCE=database` -> `PrismaWalkthroughRepository` querying PostgreSQL `content_db` via `PrismaService`.

### Walkthrough REST Endpoints (`src/modules/walkthrough/walkthrough.controller.ts`)

All 18 endpoints are read-only `GET` routes. Collections return `{ success: true, data: [...], meta: { total } }`; items return `{ success: true, data: { ... } }`.

| Endpoint | Description |
| --- | --- |
| `GET /life-areas` | List active Level 1 life areas |
| `GET /life-areas/:lifeAreaId` | Get a single life area (e.g., `L1-001`) |
| `GET /life-areas/:lifeAreaId/need-dimensions` | List Level 2 need dimensions for a life area |
| `GET /need-dimensions/:needDimensionId` | Get a single need dimension (`L2-001`) |
| `GET /need-dimensions/:needDimensionId/problem-areas` | List Level 3 problem areas for a need dimension |
| `GET /problem-areas/:problemAreaId` | Get a single problem area (`L3-001`) |
| `GET /problem-areas/:problemAreaId/problems` | List active Level 4 problems for a problem area |
| `GET /problems/:problemId` | Get a single problem (`P002`) |
| `GET /problems/:problemId/goals` | List active goals for a problem in `goalSlot` order |
| `GET /goals/:goalId` | Get a single goal (`P002-G01`) |
| `GET /problem-goals/:problemGoalId` | Get a problem-goal mapping with embedded goal (`L4G-P002-01`) |
| `GET /problem-goals/:problemGoalId/questions` | List public scenario questions in display order (no answer keys) |
| `GET /questions/:questionId` | Get a single public scenario question (`Q-P002-01`) |
| `GET /resources?type=VIDEO\|TOOL\|THUMBNAIL\|IMAGE` | List active (`status=1`) resources; optional case-insensitive `type` filter |
| `GET /resources/:resourceId` | Get a single active resource (`R-P001-T01`) |
| `GET /problem-goals/:problemGoalId/resources` | List ordered resources mapped to a problem-goal |
| `GET /problem-goals/:problemGoalId/action-plan` | Get action plan template (with completion copy) for a problem-goal |
| `GET /action-plans/:actionPlanId` | Get an action plan template by external code (`APT-P002-01`) |

> **Security Guarantee:** `bestOptionKey`, `rightAnswerMessage`, `wrongAnswerMessage`, and `keyTakeaway` on `ScenarioQuestion` are intentionally excluded from public DTOs.

---

## 3. Scaffolded Domain Services (`identity`, `assessment`, `progress`)

All three share an identical NestJS foundation:
- `src/main.ts` — Boots NestJS with `@conficircle/logger`, global `ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true })`, and `enableShutdownHooks()`.
- `src/app.module.ts` — Imports `HealthModule`, `PublisherModule`, `ConsumerModule`, and `RabbitModule.forRoot(...)`.
- `src/health/health.controller.ts` — Exposes `GET /health`.
- `src/common/jwt-auth.guard.ts` — **Stub only** (checks `REQUIRE_AUTH === "true"` and `Bearer ` prefix; does **not** verify JWT signatures yet).
- `src/messaging/rabbitmq.service.ts` — Connects lazily to `RABBITMQ_URL` (no-op standalone mode when empty).

| Service | Port | Planned Domain Scope | Missing Implementation |
| --- | :---: | --- | --- |
| **`identity-service`** | `3001` | Register, login (`bcryptjs` already in `package.json`), JWT issuance, refresh rotation, guest sessions & conversion | All controllers/services/repositories, Prisma client integration, event publishing |
| **`assessment-service`** | `3003` | Assessment retrieval (public), attempt lifecycle, answer submission, server-side scoring | All controllers/services/repositories, Prisma client integration, `assessment.completed` outbox publisher |
| **`progress-service`** | `3004` | Video/topic progress writes, daily stats, dashboard aggregation, `UserWalkthrough` state | All controllers/services/repositories, Prisma client integration, RabbitMQ consumers |

---

## 4. Shared Workspace Packages (`packages/`)

| Package | Purpose | Notes |
| --- | --- | --- |
| `@conficircle/configuration` | `BaseEnv` (`class-validator`), `SECONDS`/`MINUTES`, `parseOrigins()` | Shared validation vocabulary |
| `@conficircle/contracts` | Draft TypeScript DTOs (`RegisterUserDto`, `AuthTokensDto`, `TopicDto`, `AssessmentAttemptResultDto`, etc.) | Marked DRAFT; does not yet include Level 1-4 walkthrough DTOs |
| `@conficircle/event-schemas` | `EVENT_EXCHANGE = "conficircle.events"`, `EVENT_ROUTING_KEYS` (7 events), `EventEnvelope<T>`, payload interfaces | Ready for publisher/consumer wiring |
| `@conficircle/logger` | Single-line JSON logger + `asNestLoggerService()` adapter | **Contains redaction bug — see [`06-security-bugs-and-tech-debt.md`](./06-security-bugs-and-tech-debt.md)** |

---

## 5. Flutter Frontend Integration Notes

1. **Direct Content Service Consumption (`docs/content-service-flutter-integration.md` — Current Live State):**
   - **Production URL (Railway):** `https://conficircle-production.up.railway.app` (no trailing slash, no auth required for `GET` walkthrough routes).
   - **Flutter Mobile (Android/iOS):** Can consume directly over HTTPS.
   - **Flutter Web CORS Caveat:** `apps/content-service/src/main.ts` does **not** call `app.enableCors()`. Flutter Web clients must either route through `api-gateway` (which configures CORS) or have CORS enabled on `content-service`.
   - **Client Handling:** Handle `null` values on `video.url`, `video.thumbnail.url`, and `tool.fileUrl`, and map string `IMG-*` codes on action plans to bundled or future CDN assets.
2. **Gateway-Proxied Consumption (`docs/api/flutter-integration.md` — Target Architecture):**
   - Base URL: `http://<host>:3000` (all endpoints prefixed with `/api/v1/**`).
   - Every response includes `x-request-id` for log correlation.
   - Switch exclusively to the API Gateway once `identity`, `assessment`, and `progress` services are implemented.