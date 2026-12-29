# 01 — Architecture & Gateway Routing

## Workspace Layout Note

At the repository root (`Conficircle-/`), there are two backend-related directories:
- **`Conficircle-/backend/`** — **Active microservices monorepo** (NestJS + pnpm + 5 apps + 4 shared packages). Authoritative backend covered by this documentation.
- **`Conficircle-/confcircle/`** — **Legacy / separate single-API prototype** (`apps/api`, Prisma 5.22, OpenAPI generator, `Makefile`). Not wired into `backend/`; archive or remove once confirmed obsolete.

## Backend Directory & Service Map

```text
Conficircle-/backend/
├── apps/
│   ├── api-gateway/                  # Edge proxy, JWT verification, rate limiting, Swagger (/docs)
│   │   ├── src/
│   │   │   ├── auth/                 # AccessTokenPayload & AuthenticatedUser types
│   │   │   ├── common/               # CorrelationIdMiddleware, JwtAuthGuard, GatewayThrottlerGuard,
│   │   │   │                         # RedisThrottlerStorage, GlobalExceptionFilter, decorators
│   │   │   ├── config/config.ts      # Validated gateway env loader (stateless, no DB)
│   │   │   ├── health/               # GET /health and GET /health/ready
│   │   │   ├── messaging/            # RabbitMQ foundation (optional for gateway)
│   │   │   ├── modules/
│   │   │   │   ├── proxy/            # /api/v1/** reverse proxy + DOMAIN_TO_SERVICE routing table
│   │   │   │   └── {auth,guest,quicktips,discovery,questions,problem-profile,content,assessment,progress}/
│   │   │   │                         # Legacy in-memory /v1/* demo controllers (ENABLE_DEV_MOCKS=true)
│   │   │   ├── app.module.ts
│   │   │   ├── bootstrap.ts          # Shared HTTP pipeline (middleware, CORS, ValidationPipe, Swagger)
│   │   │   └── main.ts
│   │   ├── test/                     # 5 e2e suites (app, foundation, gateway, memory & redis rate limits)
│   │   └── Dockerfile                # 2-stage Docker build (needs hardening to match content-service)
│   │
│   ├── content-service/              # Walkthrough content API (mock JSON + PostgreSQL/Prisma modes)
│   │   ├── prisma/
│   │   │   ├── schema.prisma         # Full Level 1-4 taxonomy + resources + action plans + legacy models
│   │   │   ├── migrations/20261220000000_init/migration.sql
│   │   │   ├── seed.ts               # Idempotent transactional workbook JSON -> Postgres seeder
│   │   │   └── verify.ts             # Post-seed row-count & referential integrity verifier
│   │   ├── src/
│   │   │   ├── mock-data/workbook/   # 7 JSON exports from master workbook
│   │   │   ├── modules/walkthrough/  # WalkthroughController, Service, Mock & Prisma repositories
│   │   │   ├── prisma/prisma.service.ts
│   │   │   ├── common/, config/, health/, messaging/
│   │   │   └── main.ts               # Mounts Swagger at /api/docs
│   │   ├── test/                     # app.e2e-spec.ts, walkthrough.e2e-spec.ts, database-mode.e2e-spec.ts
│   │   ├── .env.example              # Standalone / Railway env template
│   │   └── Dockerfile                # Production-hardened 3-stage Dockerfile (non-root, Prisma verified)
│   │
│   ├── identity-service/             # Auth, sessions, guest accounts (SCAFFOLD ONLY)
│   ├── assessment-service/           # Assessments & server-side scoring (SCAFFOLD ONLY)
│   └── progress-service/             # User progress, analytics, walkthrough state (SCAFFOLD ONLY)
│
├── packages/                         # Shared workspace libraries (@conficircle/*)
│   ├── configuration/                # BaseEnv class-validator DTO, time constants, parseOrigins()
│   ├── contracts/                    # Draft cross-service HTTP DTO interfaces
│   ├── event-schemas/                # RabbitMQ exchange name, routing keys, EventEnvelope<T>, payloads
│   └── logger/                       # Structured JSON logger + NestJS LoggerService adapter
│
├── infrastructure/postgres/init/
│   └── 01-init-databases.sh          # First-boot script creating 4 logical databases
├── scripts/
│   ├── dev.sh                        # Starts all 5 compiled apps in parallel on ports 3000-3004
│   └── verify.sh                     # workspace check -> pnpm build -> prisma:validate -> pnpm test
├── docs/                             # Technical docs + docs/handover/
├── docker-compose.yml                # Local Postgres 16, Redis 7, RabbitMQ 3.13 (loopback-only)
├── package.json
├── pnpm-workspace.yaml
├── tsconfig.base.json
└── .env.example
```

## System & Data Flow Architecture

```mermaid
flowchart TB
    subgraph Clients["Client Layer"]
        FlutterMobile["Flutter Mobile App<br/>(Android / iOS)"]
        FlutterWeb["Flutter Web / Local UI"]
    end

    subgraph Edge["API Edge"]
        GW["API Gateway (:3000)<br/>• /api/v1/** Reverse Proxy<br/>• JWT Edge Verification<br/>• Rate Limiting (Memory / Redis)<br/>• Correlation IDs & CORS<br/>• Swagger UI (/docs)"]
    end

    subgraph Services["Domain Microservices (NestJS 10)"]
        ID["Identity Service (:3001)<br/>[Scaffold]<br/>Auth, Sessions, Guests"]
        CT["Content Service (:3002)<br/>[Implemented + Railway]<br/>Walkthrough API, Swagger (/api/docs)"]
        AS["Assessment Service (:3003)<br/>[Scaffold]<br/>Attempts & Server Scoring"]
        PR["Progress Service (:3004)<br/>[Scaffold]<br/>Progress, Stats, User Walkthroughs"]
    end

    subgraph Data["Data & Messaging Infrastructure (Docker Compose — 127.0.0.1)"]
        subgraph PG["PostgreSQL 16.2 (:14332 -> 5432)"]
            DB1[("identity_db")]
            DB2[("content_db<br/>(Migrated + Seeded)")]
            DB3[("assessment_db")]
            DB4[("progress_db")]
        end
        Redis[("Redis 7.2 AOF<br/>(:16379 -> 6379)<br/>Shared Rate-Limit Counters")]
        RMQ[["RabbitMQ 3.13<br/>(:56780 AMQP / :15690 UI)<br/>Exchange: conficircle.events"]]
    end

    FlutterMobile -- "Target: HTTPS /api/v1/**" --> GW
    FlutterWeb -- "CORS /api/v1/**" --> GW
    FlutterMobile -. "Current Direct Read-Only<br/>(Railway HTTPS)" .-> CT

    GW -- "/auth, /users, /guest" --> ID
    GW -- "/life-areas, /problems, /goals,<br/>/questions, /resources, /action-plans,<br/>/topics, /quicktips" --> CT
    GW -- "/assessments" --> AS
    GW -- "/progress, /dashboard" --> PR
    GW -. "RATE_LIMIT_STORAGE=redis<br/>(Atomic Lua EVAL)" .-> Redis

    ID --> DB1
    CT -- "DATA_SOURCE=database<br/>(or mock JSON)" --> DB2
    AS --> DB3
    PR --> DB4

    ID -. "Planned Events" .-> RMQ
    CT -. "Planned Events" .-> RMQ
    AS -. "Planned Events" .-> RMQ
    PR -. "Planned Events" .-> RMQ
```

## Core Architectural Rules

1. **No Cross-Service Database Access:** Each domain service owns its own Prisma schema and PostgreSQL logical database. Cross-service IDs (e.g., `userId`, `level4ProblemId`) are stored as plain scalar UUIDs with no cross-database foreign keys.
2. **Zero-Trust Edge-to-Service Identity:** `api-gateway` strips client-supplied `x-authenticated-*`, `x-user-*`, `x-internal-*`, `x-gateway-*`, and `x-forwarded-*` headers before proxying, then injects verified `x-authenticated-user-*` headers from the signed JWT. Domain services must still enforce resource ownership.
3. **Server-Side Scoring & Hidden Answer Keys:** `ScenarioQuestion.bestOptionKey`, `rightAnswerMessage`, `wrongAnswerMessage`, `QuestionOption.isCorrect`, and `AssessmentOption.isCorrect` are never returned by public `GET` endpoints.

## Gateway Proxy Routing Table (`apps/api-gateway/src/modules/proxy/routing.ts`)

All `/api/v1/<domain>/**` requests have `/api/v1` stripped before forwarding to the owning service. Unknown domains return `404`.

| Public Gateway Prefix | Owning Service | Auth Policy (`JwtAuthGuard`) | Rate-Limit Bucket |
| --- | --- | --- | --- |
| `POST /api/v1/auth/{login,register,refresh}` | `identity` | **Public** | Auth (`10 / 60s`) |
| `/api/v1/guest`, `/api/v1/guest/**` | `identity` | **Public** | Auth (`10 / 60s`) |
| `/api/v1/auth/**` (other), `/api/v1/users/**` | `identity` | **Required JWT** | General (`120 / 60s`) |
| `GET /api/v1/{topics,questions,resources,life-areas,need-dimensions,problem-areas,problems,goals,problem-goals,action-plans}/**` | `content` | **Optional JWT** (if supplied, must be valid) | General (`120 / 60s`) |
| Non-`GET` on above content paths, and `/api/v1/quicktips/**` | `content` | **Required JWT** | General (`120 / 60s`) |
| `GET /api/v1/assessments/**` | `assessment` | **Optional JWT** | General (`120 / 60s`) |
| Non-`GET /api/v1/assessments/**` | `assessment` | **Required JWT** | General (`120 / 60s`) |
| `/api/v1/progress/**`, `/api/v1/dashboard/**` | `progress` | **Required JWT** | General (`120 / 60s`) |

## Authentication, Header Forwarding & Rate Limiting Flow

1. **Edge Verification (`apps/api-gateway/src/common/jwt-auth.guard.ts`):** Verifies `Authorization: Bearer <token>` using `@nestjs/jwt` with explicit `algorithms: [config.jwtAlgorithm]` (preventing `alg: none`), `issuer`, and `audience`. Requires a non-empty string `sub` claim.
2. **Trusted Header Forwarding (`apps/api-gateway/src/modules/proxy/proxy.service.ts`):** Strips all inbound `x-authenticated-*`, `x-user-*`, `x-internal-*`, `x-gateway-*`, and `x-forwarded-*` headers, then injects:
   - `x-authenticated-user-id`
   - `x-authenticated-user-role` (defaults to `"user"`)
   - `x-authenticated-user-guest` (`"true"` | `"false"`)
   - `x-authenticated-user-email` (when present)
   - `x-request-id` (reused if matching `[A-Za-z0-9._:-]{8,128}`, otherwise UUIDv4)
3. **Rate Limiting (`apps/api-gateway/src/common/gateway-throttler.guard.ts` + `redis-throttler.storage.ts`):**
   - Keys on `user:<id>` when authenticated, or `ip:<clientIp>` when anonymous (honors `X-Forwarded-For` only when `TRUST_PROXY` is enabled).
   - Supports in-memory (`RATE_LIMIT_STORAGE=memory`) or multi-replica Redis (`RATE_LIMIT_STORAGE=redis`) via a zero-dependency RESP TCP/TLS client and atomic Lua `EVAL` script.