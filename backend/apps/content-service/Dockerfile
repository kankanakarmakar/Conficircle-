
# Multi-stage production Dockerfile for @conficircle/content-service.
# Build context: backend/ (pnpm workspace root)

# -----------------------------------------------------------------------------
# Stage 1: Builder
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS builder

RUN apk add --no-cache openssl

WORKDIR /workspace

RUN npm install -g pnpm@12.16.1

# Workspace configuration
COPY pnpm-workspace.yaml package.json pnpm-lock.yaml tsconfig.base.json ./

# Workspace package manifests
COPY packages/configuration/package.json ./packages/configuration/package.json
COPY packages/contracts/package.json ./packages/contracts/package.json
COPY packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY packages/logger/package.json ./packages/logger/package.json
COPY apps/content-service/package.json ./apps/content-service/package.json

# Install dependencies
RUN pnpm install --filter @conficircle/content-service... --frozen-lockfile

# Copy source code
COPY packages ./packages
COPY apps/content-service ./apps/content-service

# -----------------------------------------------------------------------------
# Generate Prisma Client
# -----------------------------------------------------------------------------
RUN pnpm --filter @conficircle/content-service exec prisma generate --schema prisma/schema.prisma

# Verify generated Prisma Client
RUN echo "=== Prisma Client Debug ===" && \
    find /workspace -type d -path "*/.prisma/client" -print && \
    echo "=== Prisma Package ===" && \
    node -e "console.log(require.resolve('@prisma/client/package.json', {paths: ['/workspace/apps/content-service']}))"

# Build service and workspace dependencies
RUN pnpm --filter @conficircle/content-service... build

# Copy generated Prisma Client to a temporary location
RUN set -eux; \
    mkdir -p /prisma-generated; \
    PRISMA_DIR=$(node -e "const path = require('path'); console.log(path.resolve(path.dirname(require.resolve('@prisma/client/package.json', { paths: ['/workspace/apps/content-service'] })), '../../.prisma'));"); \
    echo "Copying Prisma Client from: $PRISMA_DIR"; \
    test -f "$PRISMA_DIR/client/index.js"; \
    cp -R "$PRISMA_DIR" /prisma-generated/.prisma

# -----------------------------------------------------------------------------
# Stage 2: Production dependencies
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS prod-deps

RUN apk add --no-cache openssl

WORKDIR /workspace

RUN npm install -g pnpm@12.16.1

# Workspace configuration
COPY pnpm-workspace.yaml package.json pnpm-lock.yaml ./

# Workspace package manifests
COPY packages/configuration/package.json ./packages/configuration/package.json
COPY packages/contracts/package.json ./packages/contracts/package.json
COPY packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY packages/logger/package.json ./packages/logger/package.json
COPY apps/content-service/package.json ./apps/content-service/package.json

# Install production dependencies
RUN pnpm install --filter @conficircle/content-service... --prod --frozen-lockfile

# -----------------------------------------------------------------------------
# Stage 3: Production runtime
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS production

RUN apk add --no-cache openssl

WORKDIR /workspace

ENV NODE_ENV=production

# Copy production dependencies
COPY --from=prod-deps --chown=node:node /workspace/node_modules ./node_modules
COPY --from=prod-deps --chown=node:node /workspace/packages/configuration/node_modules ./packages/configuration/node_modules
COPY --from=prod-deps --chown=node:node /workspace/apps/content-service/node_modules ./apps/content-service/node_modules

# Copy generated Prisma Client temporarily
COPY --from=builder /prisma-generated/.prisma /tmp/prisma-generated/.prisma

# Install generated Prisma Client at the actual pnpm virtual-store location
RUN set -eux; \
    CLIENT_PACKAGE=$(node -e "console.log(require.resolve('@prisma/client/package.json', {paths: ['/workspace/apps/content-service']}))"); \
    CLIENT_DIR=$(dirname "$CLIENT_PACKAGE"); \
    PRISMA_TARGET=$(node -e "const path=require('path'); console.log(path.resolve(process.argv[1], '../../.prisma'))" "$CLIENT_DIR"); \
    echo "Production Prisma Client location: $PRISMA_TARGET"; \
    mkdir -p "$PRISMA_TARGET"; \
    cp -R /tmp/prisma-generated/.prisma/. "$PRISMA_TARGET"/; \
    test -f "$PRISMA_TARGET/client/index.js"; \
    chown -R node:node "$PRISMA_TARGET"; \
    echo "Prisma Client successfully installed in production image"

# Verify Prisma Client can be loaded
RUN node -e "const {PrismaClient} = require('@prisma/client'); console.log('Prisma Client runtime verification:', typeof PrismaClient)"

# Copy built shared packages
COPY --from=builder --chown=node:node /workspace/packages/configuration/package.json ./packages/configuration/package.json
COPY --from=builder --chown=node:node /workspace/packages/configuration/dist ./packages/configuration/dist

COPY --from=builder --chown=node:node /workspace/packages/contracts/package.json ./packages/contracts/package.json
COPY --from=builder --chown=node:node /workspace/packages/contracts/dist ./packages/contracts/dist

COPY --from=builder --chown=node:node /workspace/packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY --from=builder --chown=node:node /workspace/packages/event-schemas/dist ./packages/event-schemas/dist

COPY --from=builder --chown=node:node /workspace/packages/logger/package.json ./packages/logger/package.json
COPY --from=builder --chown=node:node /workspace/packages/logger/dist ./packages/logger/dist

# Copy built content-service
COPY --from=builder --chown=node:node /workspace/apps/content-service/package.json ./apps/content-service/package.json
COPY --from=builder --chown=node:node /workspace/apps/content-service/dist ./apps/content-service/dist
COPY --from=builder --chown=node:node /workspace/apps/content-service/prisma ./apps/content-service/prisma

# Run as non-root user
USER node

EXPOSE 3000

CMD ["node", "apps/content-service/dist/main.js"]
