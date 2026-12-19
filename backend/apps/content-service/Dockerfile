# # Multi-stage build. Run Docker builds from the backend/ root,
# # which hosts the pnpm workspace.
# FROM node:20.18.1-alpine AS build
# WORKDIR /workspace
# RUN corepack enable
# COPY pnpm-workspace.yaml package.json tsconfig.base.json ./
# COPY packages ./packages
# COPY apps/content-service ./apps/content-service
# RUN pnpm install --filter=./apps/content-service
# RUN pnpm --filter ./apps/content-service build

# FROM node:20.18.1-alpine
# WORKDIR /workspace
# ENV NODE_ENV=production
# COPY --from=build /workspace /workspace
# EXPOSE 3000
# CMD ["node", "apps/content-service/dist/main.js"]


# Stage 1: Build
FROM node:20.18.1-alpine AS build

WORKDIR /workspace

RUN corepack enable

# Copy workspace configuration and lockfile
COPY pnpm-workspace.yaml package.json pnpm-lock.yaml tsconfig.base.json ./

# Copy shared packages
COPY packages ./packages

# Copy only content-service
COPY apps/content-service ./apps/content-service

# Install dependencies for content-service and workspace dependencies
RUN pnpm install --filter ./apps/content-service... --frozen-lockfile

# Generate Prisma Client if required by this service
RUN pnpm --filter ./apps/content-service exec prisma generate

# Build only content-service
RUN pnpm --filter ./apps/content-service build


# Stage 2: Production
FROM node:20.18.1-alpine AS production

WORKDIR /workspace

ENV NODE_ENV=production

RUN corepack enable

COPY --from=build /workspace /workspace

EXPOSE 3000

CMD ["node", "apps/content-service/dist/main.js"]
