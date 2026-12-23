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

# Generate Prisma Client
RUN pnpm --filter @conficircle/content-service exec prisma generate --schema prisma/schema.prisma

# Build service and required workspace dependencies only
RUN pnpm --filter @conficircle/content-service... build

# Stage generated Prisma Client (including query engine) from exact pnpm virtual-store realpath
RUN set -eux; \
    mkdir -p /prisma-generated; \
    PRISMA_DIR=$(node -e "const fs = require('fs'); const path = require('path'); const pkg = fs.realpathSync(require.resolve('@prisma/client/package.json', { paths: ['/workspace/apps/content-service'] })); console.log(path.resolve(path.dirname(pkg), '../../.prisma'));"); \
    echo "Copying generated Prisma Client from: $PRISMA_DIR"; \
    test -f "$PRISMA_DIR/client/index.js"; \
    ls "$PRISMA_DIR"/client/libquery_engine-*.so.node >/dev/null; \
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

# Install production dependencies only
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

# Copy generated Prisma Client into exact pnpm virtual-store location, replacing uninitialized stub
COPY --from=builder /prisma-generated/.prisma /tmp/prisma-generated/.prisma

RUN set -eux; \
    CLIENT_PACKAGE=$(node -e "const fs = require('fs'); console.log(fs.realpathSync(require.resolve('@prisma/client/package.json', { paths: ['/workspace/apps/content-service'] })));"); \
    CLIENT_DIR=$(dirname "$CLIENT_PACKAGE"); \
    PRISMA_TARGET=$(node -e "const path = require('path'); console.log(path.resolve(process.argv[1], '../../.prisma'));" "$CLIENT_DIR"); \
    echo "Installing generated Prisma Client into: $PRISMA_TARGET"; \
    rm -rf "$PRISMA_TARGET"; \
    cp -R /tmp/prisma-generated/.prisma "$PRISMA_TARGET"; \
    rm -rf /tmp/prisma-generated; \
    test -f "$PRISMA_TARGET/client/index.js"; \
    ls "$PRISMA_TARGET"/client/libquery_engine-*.so.node >/dev/null; \
    chown -R node:node "$PRISMA_TARGET"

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

# Build-time verification as non-root runtime user:
# 1. Resolves @prisma/client from content-service package context
# 2. Instantiates PrismaClient (fails immediately if uninitialized stub is loaded)
# 3. Confirms generated schema models and query engine binary are present
# 4. Confirms no temporary builder staging directory remains
RUN node -e "\
const fs = require('fs'); \
const path = require('path'); \
const { createRequire } = require('module'); \
if (fs.existsSync('/tmp/prisma-generated')) { throw new Error('/tmp/prisma-generated was not cleaned up'); } \
const serviceRequire = createRequire('/workspace/apps/content-service/package.json'); \
const clientPkg = fs.realpathSync(serviceRequire.resolve('@prisma/client/package.json')); \
const prismaClientDir = path.resolve(path.dirname(clientPkg), '../../.prisma/client'); \
const engines = fs.readdirSync(prismaClientDir).filter((f) => f.startsWith('libquery_engine-') && f.endsWith('.so.node')); \
if (engines.length === 0) { throw new Error('Prisma query engine binary missing in ' + prismaClientDir); } \
const { PrismaClient } = serviceRequire('@prisma/client'); \
const client = new PrismaClient(); \
if (typeof client.level1LifeArea?.findMany !== 'function' || typeof client.actionPlanTemplate?.findMany !== 'function') { \
  throw new Error('Generated PrismaClient models are missing'); \
} \
console.log('Prisma Client verified:', { clientPkg, prismaClientDir, engines }); \
"

EXPOSE 3000

CMD ["node", "apps/content-service/dist/main.js"]
