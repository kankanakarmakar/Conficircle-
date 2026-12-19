# Multi-stage production Dockerfile for @conficircle/content-service.
# Build context MUST be the `backend/` directory (pnpm workspace root).
# Example:
#   docker build -f apps/content-service/Dockerfile -t conficircle-content-service .

# -----------------------------------------------------------------------------
# Stage 1: Install workspace deps, generate Prisma Client, build service + deps
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS builder

RUN apk add --no-cache openssl

WORKDIR /workspace

# Install exact pnpm version directly via npm to avoid Corepack keyid errors
RUN npm install -g pnpm@12.16.1

# Copy workspace configuration and lockfile first for layer caching
COPY pnpm-workspace.yaml package.json pnpm-lock.yaml tsconfig.base.json ./

# Copy manifests for required shared packages and content-service
COPY packages/configuration/package.json ./packages/configuration/package.json
COPY packages/contracts/package.json ./packages/contracts/package.json
COPY packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY packages/logger/package.json ./packages/logger/package.json
COPY apps/content-service/package.json ./apps/content-service/package.json

# Install dependencies only for content-service and its workspace dependencies
RUN pnpm install --filter @conficircle/content-service... --frozen-lockfile

# Copy source files for shared packages and content-service (including Prisma schema)
COPY packages ./packages
COPY apps/content-service ./apps/content-service

# Generate Prisma Client for content-service
RUN pnpm --filter @conficircle/content-service exec prisma generate --schema prisma/schema.prisma

# Build content-service and its required workspace dependencies only
RUN pnpm --filter @conficircle/content-service... build

# Stage generated Prisma Client to a deterministic path for the production image
RUN mkdir -p /prisma-generated && \
    PRISMA_DIR=$(node -e "const path = require('path'); console.log(path.resolve(path.dirname(require.resolve('@prisma/client/package.json', { paths: ['/workspace/apps/content-service'] })), '../../.prisma'));") && \
    cp -r "$PRISMA_DIR" /prisma-generated/.prisma

# -----------------------------------------------------------------------------
# Stage 2: Install production-only dependencies
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS prod-deps

RUN apk add --no-cache openssl

WORKDIR /workspace

RUN npm install -g pnpm@12.16.1

COPY pnpm-workspace.yaml package.json pnpm-lock.yaml ./
COPY packages/configuration/package.json ./packages/configuration/package.json
COPY packages/contracts/package.json ./packages/contracts/package.json
COPY packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY packages/logger/package.json ./packages/logger/package.json
COPY apps/content-service/package.json ./apps/content-service/package.json

RUN pnpm install --filter @conficircle/content-service... --prod --frozen-lockfile

# -----------------------------------------------------------------------------
# Stage 3: Minimal production runtime
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS production

RUN apk add --no-cache openssl

WORKDIR /workspace

ENV NODE_ENV=production

# Copy production node_modules (root + workspace packages + content-service)
COPY --from=prod-deps --chown=node:node /workspace/node_modules ./node_modules
COPY --from=prod-deps --chown=node:node /workspace/packages/configuration/node_modules ./packages/configuration/node_modules
COPY --from=prod-deps --chown=node:node /workspace/apps/content-service/node_modules ./apps/content-service/node_modules

# Copy generated Prisma Client where @prisma/client resolves .prisma/client
COPY --from=builder --chown=node:node /prisma-generated/.prisma ./node_modules/.prisma

# Copy built shared packages (package.json + compiled dist only)
COPY --from=builder --chown=node:node /workspace/packages/configuration/package.json ./packages/configuration/package.json
COPY --from=builder --chown=node:node /workspace/packages/configuration/dist ./packages/configuration/dist
COPY --from=builder --chown=node:node /workspace/packages/contracts/package.json ./packages/contracts/package.json
COPY --from=builder --chown=node:node /workspace/packages/contracts/dist ./packages/contracts/dist
COPY --from=builder --chown=node:node /workspace/packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY --from=builder --chown=node:node /workspace/packages/event-schemas/dist ./packages/event-schemas/dist
COPY --from=builder --chown=node:node /workspace/packages/logger/package.json ./packages/logger/package.json
COPY --from=builder --chown=node:node /workspace/packages/logger/dist ./packages/logger/dist

# Copy built content-service and Prisma schema
COPY --from=builder --chown=node:node /workspace/apps/content-service/package.json ./apps/content-service/package.json
COPY --from=builder --chown=node:node /workspace/apps/content-service/dist ./apps/content-service/dist
COPY --from=builder --chown=node:node /workspace/apps/content-service/prisma ./apps/content-service/prisma

USER node

EXPOSE 3000

CMD ["node", "apps/content-service/dist/main.js"]
