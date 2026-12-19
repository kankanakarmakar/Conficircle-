# Backend Folder Structure

This guide documents the shareable source and configuration layout of the
ConfCircle backend monorepo. Generated output, installed dependencies,
machine-specific environment files, and locally ignored documents are omitted.

```text
backend/
├── apps/
│   ├── api-gateway/
│   │   ├── src/
│   │   │   ├── auth/
│   │   │   │   └── access-token-payload.ts
│   │   │   ├── common/
│   │   │   │   ├── decorators/
│   │   │   │   │   ├── optional-auth.decorator.ts
│   │   │   │   │   └── public.decorator.ts
│   │   │   │   ├── correlation-id.middleware.ts
│   │   │   │   ├── gateway-throttler.guard.ts
│   │   │   │   ├── global-exception.filter.ts
│   │   │   │   ├── http-exceptions.ts
│   │   │   │   └── jwt-auth.guard.ts
│   │   │   ├── config/
│   │   │   │   └── config.ts
│   │   │   ├── health/
│   │   │   │   ├── health.controller.ts
│   │   │   │   └── health.module.ts
│   │   │   ├── messaging/
│   │   │   │   ├── consumer/
│   │   │   │   │   └── consumer.module.ts
│   │   │   │   ├── publisher/
│   │   │   │   │   └── publisher.module.ts
│   │   │   │   ├── rabbit.module.ts
│   │   │   │   └── rabbitmq.service.ts
│   │   │   ├── modules/
│   │   │   │   ├── assessment/
│   │   │   │   │   ├── dto/assessment.dto.ts
│   │   │   │   │   ├── assessment.controller.ts
│   │   │   │   │   ├── assessment.module.ts
│   │   │   │   │   └── assessment.service.ts
│   │   │   │   ├── auth/
│   │   │   │   │   ├── dto/auth.dto.ts
│   │   │   │   │   ├── auth.controller.ts
│   │   │   │   │   ├── auth.module.ts
│   │   │   │   │   └── auth.service.ts
│   │   │   │   ├── content/
│   │   │   │   │   ├── dto/content.dto.ts
│   │   │   │   │   ├── content.controller.ts
│   │   │   │   │   ├── content.module.ts
│   │   │   │   │   └── content.service.ts
│   │   │   │   ├── discovery/
│   │   │   │   │   ├── dto/discovery.dto.ts
│   │   │   │   │   ├── discovery.controller.ts
│   │   │   │   │   ├── discovery.module.ts
│   │   │   │   │   └── discovery.service.ts
│   │   │   │   ├── guest/
│   │   │   │   │   ├── dto/guest.dto.ts
│   │   │   │   │   ├── guest.controller.ts
│   │   │   │   │   ├── guest.module.ts
│   │   │   │   │   └── guest.service.ts
│   │   │   │   ├── problem-profile/
│   │   │   │   │   ├── dto/problem-profile.dto.ts
│   │   │   │   │   ├── problem-profile.controller.ts
│   │   │   │   │   ├── problem-profile.module.ts
│   │   │   │   │   └── problem-profile.service.ts
│   │   │   │   ├── progress/
│   │   │   │   │   ├── dto/progress.dto.ts
│   │   │   │   │   ├── progress.controller.ts
│   │   │   │   │   ├── progress.module.ts
│   │   │   │   │   └── progress.service.ts
│   │   │   │   ├── proxy/
│   │   │   │   │   ├── proxy.controller.ts
│   │   │   │   │   ├── proxy.module.ts
│   │   │   │   │   ├── proxy.service.ts
│   │   │   │   │   └── routing.ts
│   │   │   │   ├── questions/
│   │   │   │   │   ├── dto/question.dto.ts
│   │   │   │   │   ├── questions.controller.ts
│   │   │   │   │   ├── questions.module.ts
│   │   │   │   │   └── questions.service.ts
│   │   │   │   └── quicktips/
│   │   │   │       ├── dto/quicktip.dto.ts
│   │   │   │       ├── quicktips.controller.ts
│   │   │   │       ├── quicktips.module.ts
│   │   │   │       └── quicktips.service.ts
│   │   │   ├── app.module.ts
│   │   │   ├── bootstrap.ts
│   │   │   └── main.ts
│   │   ├── test/
│   │   │   ├── app.e2e-spec.ts
│   │   │   ├── foundation-endpoints.e2e-spec.ts
│   │   │   ├── gateway.e2e-spec.ts
│   │   │   └── gateway-rate-limit.e2e-spec.ts
│   │   ├── Dockerfile
│   │   ├── jest.config.js
│   │   ├── package.json
│   │   ├── README.md
│   │   ├── tsconfig.json
│   │   └── tsconfig.test.json
│   ├── assessment-service/
│   │   ├── prisma/schema.prisma
│   │   ├── src/
│   │   │   ├── common/
│   │   │   │   ├── correlation-id.middleware.ts
│   │   │   │   ├── global-exception.filter.ts
│   │   │   │   └── jwt-auth.guard.ts
│   │   │   ├── config/config.ts
│   │   │   ├── health/
│   │   │   │   ├── health.controller.ts
│   │   │   │   └── health.module.ts
│   │   │   ├── messaging/
│   │   │   │   ├── consumer/consumer.module.ts
│   │   │   │   ├── publisher/publisher.module.ts
│   │   │   │   ├── rabbit.module.ts
│   │   │   │   └── rabbitmq.service.ts
│   │   │   ├── app.module.ts
│   │   │   └── main.ts
│   │   ├── test/app.e2e-spec.ts
│   │   ├── Dockerfile
│   │   ├── jest.config.js
│   │   ├── package.json
│   │   ├── tsconfig.json
│   │   └── tsconfig.test.json
│   ├── content-service/
│   │   ├── prisma/schema.prisma
│   │   ├── src/
│   │   │   ├── common/
│   │   │   │   ├── correlation-id.middleware.ts
│   │   │   │   ├── global-exception.filter.ts
│   │   │   │   └── jwt-auth.guard.ts
│   │   │   ├── config/config.ts
│   │   │   ├── health/
│   │   │   │   ├── health.controller.ts
│   │   │   │   └── health.module.ts
│   │   │   ├── mock-data/
│   │   │   │   ├── workbook/
│   │   │   │   │   ├── action-plans.json
│   │   │   │   │   ├── completion.json
│   │   │   │   │   ├── goals.json
│   │   │   │   │   ├── practical-tools.json
│   │   │   │   │   ├── problem-master.json
│   │   │   │   │   ├── scenario-questions.json
│   │   │   │   │   └── videos.json
│   │   │   │   ├── walkthrough-data.ts
│   │   │   │   └── walkthrough.types.ts
│   │   │   ├── messaging/
│   │   │   │   ├── consumer/consumer.module.ts
│   │   │   │   ├── publisher/publisher.module.ts
│   │   │   │   ├── rabbit.module.ts
│   │   │   │   └── rabbitmq.service.ts
│   │   │   ├── modules/walkthrough/
│   │   │   │   ├── walkthrough.controller.ts
│   │   │   │   ├── walkthrough.module.ts
│   │   │   │   └── walkthrough.service.ts
│   │   │   ├── app.module.ts
│   │   │   └── main.ts
│   │   ├── test/app.e2e-spec.ts
│   │   ├── test/walkthrough.e2e-spec.ts
│   │   ├── Dockerfile
│   │   ├── jest.config.js
│   │   ├── package.json
│   │   ├── tsconfig.json
│   │   └── tsconfig.test.json
│   ├── identity-service/
│   │   ├── prisma/schema.prisma
│   │   ├── src/
│   │   │   ├── common/
│   │   │   │   ├── correlation-id.middleware.ts
│   │   │   │   ├── global-exception.filter.ts
│   │   │   │   └── jwt-auth.guard.ts
│   │   │   ├── config/config.ts
│   │   │   ├── health/
│   │   │   │   ├── health.controller.ts
│   │   │   │   └── health.module.ts
│   │   │   ├── messaging/
│   │   │   │   ├── consumer/consumer.module.ts
│   │   │   │   ├── publisher/publisher.module.ts
│   │   │   │   ├── rabbit.module.ts
│   │   │   │   └── rabbitmq.service.ts
│   │   │   ├── app.module.ts
│   │   │   └── main.ts
│   │   ├── test/app.e2e-spec.ts
│   │   ├── Dockerfile
│   │   ├── jest.config.js
│   │   ├── package.json
│   │   ├── tsconfig.json
│   │   └── tsconfig.test.json
│   └── progress-service/
│       ├── prisma/schema.prisma
│       ├── src/
│       │   ├── common/
│       │   │   ├── correlation-id.middleware.ts
│       │   │   ├── global-exception.filter.ts
│       │   │   └── jwt-auth.guard.ts
│       │   ├── config/config.ts
│       │   ├── health/
│       │   │   ├── health.controller.ts
│       │   │   └── health.module.ts
│       │   ├── messaging/
│       │   │   ├── consumer/consumer.module.ts
│       │   │   ├── publisher/publisher.module.ts
│       │   │   ├── rabbit.module.ts
│       │   │   └── rabbitmq.service.ts
│       │   ├── app.module.ts
│       │   └── main.ts
│       ├── test/app.e2e-spec.ts
│       ├── Dockerfile
│       ├── jest.config.js
│       ├── package.json
│       ├── tsconfig.json
│       └── tsconfig.test.json
├── docs/
│   ├── api/
│   │   ├── flutter-integration.md
│   │   ├── problem-walkthrough.md
│   │   └── rabbitmq.md
│   ├── architecture/overview.md
│   ├── database/
│   │   ├── ownership-matrix.md
│   │   ├── workbook-mapping.md
│   │   └── setup.md
│   ├── decisions/0001-sourcing-models.md
│   ├── docker-setup.md
│   ├── environment-setup.md
│   └── PROJECT-WALKTHROUGH.md
├── infrastructure/
│   └── postgres/
│       └── init/01-init-databases.sh
├── packages/
│   ├── configuration/
│   │   ├── src/index.ts
│   │   ├── package.json
│   │   └── tsconfig.json
│   ├── contracts/
│   │   ├── src/index.ts
│   │   ├── package.json
│   │   └── tsconfig.json
│   ├── event-schemas/
│   │   ├── src/index.ts
│   │   ├── package.json
│   │   └── tsconfig.json
│   └── logger/
│       ├── src/index.ts
│       ├── package.json
│       └── tsconfig.json
├── scripts/
│   ├── dev.sh
│   └── verify.sh
├── .env.example
├── .gitignore
├── docker-compose.yml
├── FOLDER-STRUCTURE.md
├── package.json
├── pnpm-lock.yaml
├── pnpm-workspace.yaml
├── README.md
└── tsconfig.base.json
```

## What the main areas contain

- **`apps/`** — The API gateway and four NestJS services: identity, content,
  assessment, and progress. Each domain service has its own Prisma schema,
  health endpoint, shared request/authentication infrastructure, messaging
  foundation, and end-to-end test.
- **`packages/`** — Shared configuration, API contracts, event schemas, and
  logging code used across applications.
- **`infrastructure/`** — Local infrastructure setup files, including the
  PostgreSQL database initialization script.
- **`docs/`** — API integration notes, architecture, database setup and
  ownership, decisions, environment/Docker setup, and a project walkthrough.
- **`scripts/`** — Development and verification helper scripts.
- **Root files** — pnpm workspace/package configuration, shared TypeScript
  configuration, Docker Compose services, and the backend overview.

The local `My docs/` folder and `.env` files are ignored by Git and are not
included in this shareable tree. Generated `dist/`, `coverage/`, and installed
`node_modules/` directories are also omitted.
