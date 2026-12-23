
# Multi-stage production Dockerfile for @conficircle/content-service.
# Build context: backend/ (pnpm workspace root)

# -----------------------------------------------------------------------------
# Stage 1: Builder
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS builder

RUN apk add --no-cache openssl

WORKDIR /workspace

RUN npm install -g pnpm@12.16.1

COPY pnpm-workspace.yaml package.json pnpm-lock.yaml tsconfig.base.json ./

COPY packages/configuration/package.json ./packages/configuration/package.json
COPY packages/contracts/package.json ./packages/contracts/package.json
COPY packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY packages/logger/package.json ./packages/logger/package.json
COPY apps/content-service/package.json ./apps/content-service/package.json

RUN pnpm install --filter @conficircle/content-service... --frozen-lockfile

COPY packages ./packages
COPY apps/content-service ./apps/content-service

# Generate Prisma Client
RUN pnpm --filter @conficircle/content-service exec prisma generate --schema prisma/schema.prisma

# DEBUG: Verify generated Prisma Client
RUN echo "=== Prisma Client Debug ===" && \
    find /workspace -type d -path "*/.prisma/client" -print && \
    echo "=== Prisma Package ===" && \
    node -e "console.log(require.resolve('@prisma/client', {paths: ['/workspace/apps/content-service']}))"

# Build service and dependencies
RUN pnpm --filter @conficircle/content-service... build

# Copy generated Prisma Client
RUN mkdir -p /prisma-generated && \
    PRISMA_DIR=$(node -e "const path = require('path'); console.log(path.resolve(path.dirname(require.resolve('@prisma/client/package.json', { paths: ['/workspace/apps/content-service'] })), '../../.prisma'));") && \
    echo "Copying Prisma Client from: $PRISMA_DIR" && \
    test -d "$PRISMA_DIR/client" && \
    cp -r "$PRISMA_DIR" /prisma-generated/.prisma

# -----------------------------------------------------------------------------
# Stage 2: Production dependencies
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
# Stage 3: Production runtime
# -----------------------------------------------------------------------------
FROM node:20.18.1-alpine AS production

RUN apk add --no-cache openssl

WORKDIR /workspace

ENV NODE_ENV=production

COPY --from=prod-deps --chown=node:node /workspace/node_modules ./node_modules
COPY --from=prod-deps --chown=node:node /workspace/packages/configuration/node_modules ./packages/configuration/node_modules
COPY --from=prod-deps --chown=node:node /workspace/apps/content-service/node_modules ./apps/content-service/node_modules

# Copy generated Prisma Client
COPY --from=builder --chown=node:node /prisma-generated/.prisma ./node_modules/.prisma

# Copy built shared packages
COPY --from=builder --chown=node:node /workspace/packages/configuration/package.json ./packages/configuration/package.json
COPY --from=builder --chown=node:node /workspace/packages/configuration/dist ./packages/configuration/dist

COPY --from=builder --chown=node:node /workspace/packages/contracts/package.json ./packages/contracts/package.json
COPY --from=builder --chown=node:node /workspace/packages/contracts/dist ./packages/contracts/dist

COPY --from=builder --chown=node:node /workspace/packages/event-schemas/package.json ./packages/event-schemas/package.json
COPY --from=builder --chown=node:node /workspace/packages/event-schemas/dist ./packages/event-schemas/dist

COPY --from=builder --chown=node:node /workspace/packages/logger/package.json ./packages/logger/package.json
COPY --from=builder --chown=node:node /workspace/packages/logger/dist ./packages/logger/dist

# Copy content-service
COPY --from=builder --chown=node:node /workspace/apps/content-service/package.json ./apps/content-service/package.json
COPY --from=builder --chown=node:node /workspace/apps/content-service/dist ./apps/content-service/dist
COPY --from=builder --chown=node:node /workspace/apps/content-service/prisma ./apps/content-service/prisma

USER node

EXPOSE 3000

CMD ["node", "apps/content-service/dist/main.js"]
