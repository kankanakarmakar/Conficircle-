/**
 * Typed, validated environment configuration for the API Gateway.
 *
 * The gateway is a stateless edge process: it deliberately has no
 * database URL and never owns Prisma models. Downstream service
 * addresses are configuration, not user input.
 */

export type ServiceName = "identity" | "content" | "assessment" | "progress";

export interface ServiceUrls {
  identity: string;
  content: string;
  assessment: string;
  progress: string;
}

export interface AppConfig {
  nodeEnv: "development" | "test" | "production";
  port: number;
  logLevel: string;

  serviceUrls: ServiceUrls;

  requestTimeoutMs: number;
  bodyLimit: string;

  /** Optional messaging/coordination endpoints (not used for request proxying). */
  rabbitUrl: string;
  redisUrl: string;

  jwtSecret: string;
  jwtPublicKey?: string;
  jwtAlgorithm: string;
  jwtIssuer?: string;
  jwtAudience?: string;
  /** True when the well-known development secret is in use. */
  jwtUsingDevFallback: boolean;

  corsOrigins: string[];
  corsCredentials: boolean;

  rateLimitTtl: number;
  rateLimitMax: number;
  authRateLimitTtl: number;
  authRateLimitMax: number;
  /** "memory" (single-instance) or "redis" (shared across replicas). */
  rateLimitStorage: "memory" | "redis";
  rateLimitPrefix: string;
  rateLimitFailOpen: boolean;

  trustProxy: boolean | number;

  /**
   * Legacy in-memory demo controllers under `/v1/*`. They are useful for
   * local UI work but must never be mounted in production.
   */
  enableDevMocks: boolean;
}

const DEV_JWT_FALLBACK = "conficircle-insecure-development-secret-change-me";

const JWT_ALGORITHMS = new Set([
  "HS256",
  "HS384",
  "HS512",
  "RS256",
  "RS384",
  "RS512",
  "ES256",
  "ES384",
  "ES512",
]);

function positiveInt(value: string | undefined, fallback: number, name: string): number {
  if (value === undefined || value === "") return fallback;
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    throw new Error(`${name} must be a positive number`);
  }
  return Math.floor(parsed);
}

function parseBoolean(value: string | undefined, fallback: boolean): boolean {
  if (value === undefined || value === "") return fallback;
  return ["1", "true", "yes", "on"].includes(value.toLowerCase());
}

function validServiceUrl(value: string | undefined, fallback: string, name: string): string {
  const raw = (value ?? fallback).trim();
  let parsed: URL;
  try {
    parsed = new URL(raw);
  } catch {
    throw new Error(`${name} must be an absolute http(s) URL`);
  }
  if (!["http:", "https:"].includes(parsed.protocol)) {
    throw new Error(`${name} must use http or https`);
  }
  // Do not accept userinfo in upstream URLs: it would leak via errors/logs.
  if (parsed.username || parsed.password) {
    throw new Error(`${name} must not contain credentials`);
  }
  return raw.replace(/\/+$/, "");
}

/** Allowed browser origins, parsed from a comma-separated list. */
export function parseCorsOrigins(env: NodeJS.ProcessEnv = process.env): string[] {
  const raw =
    env.CORS_ORIGINS ??
    [
      "http://localhost:8080",
      "http://127.0.0.1:8080",
      "http://localhost:5000",
      "http://localhost:5173",
      "http://localhost:3000",
    ].join(",");
  return raw
    .split(",")
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0);
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const port = positiveInt(env.PORT, 3000, "PORT");

  const nodeEnv = env.NODE_ENV ?? "development";
  if (!["development", "test", "production"].includes(nodeEnv)) {
    throw new Error(`Invalid NODE_ENV: ${nodeEnv}`);
  }

  const jwtAlgorithm = (env.JWT_ALGORITHM ?? "HS256").toUpperCase();
  if (!JWT_ALGORITHMS.has(jwtAlgorithm)) {
    throw new Error(`Unsupported JWT_ALGORITHM: ${jwtAlgorithm}`);
  }

  const jwtPublicKey = env.JWT_PUBLIC_KEY?.replace(/\\n/g, "\n").trim() || undefined;
  let jwtSecret = env.JWT_SECRET?.trim() ?? "";
  const isHmac = jwtAlgorithm.startsWith("HS");
  let jwtUsingDevFallback = false;

  if (isHmac) {
    if (!jwtSecret) {
      if (nodeEnv === "production") {
        throw new Error("JWT_SECRET is required for HMAC JWT algorithms in production");
      }
      jwtSecret = DEV_JWT_FALLBACK;
      jwtUsingDevFallback = true;
    }
  } else if (!jwtPublicKey) {
    throw new Error(`JWT_PUBLIC_KEY is required for ${jwtAlgorithm} JWT algorithms`);
  }

  const rateLimitStorage = (env.RATE_LIMIT_STORAGE ?? "memory").toLowerCase();
  if (rateLimitStorage !== "memory" && rateLimitStorage !== "redis") {
    throw new Error("RATE_LIMIT_STORAGE must be 'memory' or 'redis'");
  }
  const redisUrl = (env.REDIS_URL ?? "").trim();
  if (rateLimitStorage === "redis") {
    if (!redisUrl) {
      throw new Error("REDIS_URL is required when RATE_LIMIT_STORAGE=redis");
    }
    let parsedRedis: URL;
    try {
      parsedRedis = new URL(redisUrl);
    } catch {
      throw new Error("REDIS_URL must be a valid redis:// or rediss:// URL");
    }
    if (parsedRedis.protocol !== "redis:" && parsedRedis.protocol !== "rediss:") {
      throw new Error("REDIS_URL must use redis:// or rediss:// protocol");
    }
  }

  const trustProxyRaw = env.TRUST_PROXY;
  let trustProxy: boolean | number = false;
  if (trustProxyRaw !== undefined && trustProxyRaw !== "") {
    const asNumber = Number(trustProxyRaw);
    trustProxy = Number.isFinite(asNumber) ? asNumber : parseBoolean(trustProxyRaw, false);
  }

  return {
    nodeEnv: nodeEnv as AppConfig["nodeEnv"],
    port,
    logLevel: env.LOG_LEVEL ?? "info",

    serviceUrls: {
      identity: validServiceUrl(env.IDENTITY_SERVICE_URL, "http://localhost:3001", "IDENTITY_SERVICE_URL"),
      content: validServiceUrl(env.CONTENT_SERVICE_URL, "http://localhost:3002", "CONTENT_SERVICE_URL"),
      assessment: validServiceUrl(
        env.ASSESSMENT_SERVICE_URL,
        "http://localhost:3003",
        "ASSESSMENT_SERVICE_URL",
      ),
      progress: validServiceUrl(env.PROGRESS_SERVICE_URL, "http://localhost:3004", "PROGRESS_SERVICE_URL"),
    },

    requestTimeoutMs: positiveInt(env.REQUEST_TIMEOUT_MS, 10_000, "REQUEST_TIMEOUT_MS"),
    bodyLimit: env.REQUEST_BODY_LIMIT?.trim() || "1mb",

    rabbitUrl: env.RABBITMQ_URL ?? "",
    redisUrl,

    jwtSecret,
    jwtPublicKey,
    jwtAlgorithm,
    jwtIssuer: env.JWT_ISSUER?.trim() || undefined,
    jwtAudience: env.JWT_AUDIENCE?.trim() || undefined,
    jwtUsingDevFallback,

    corsOrigins: parseCorsOrigins(env),
    corsCredentials: parseBoolean(env.CORS_CREDENTIALS, false),

    rateLimitTtl: positiveInt(env.RATE_LIMIT_TTL, 60_000, "RATE_LIMIT_TTL"),
    rateLimitMax: positiveInt(env.RATE_LIMIT_MAX, 120, "RATE_LIMIT_MAX"),
    authRateLimitTtl: positiveInt(env.AUTH_RATE_LIMIT_TTL, 60_000, "AUTH_RATE_LIMIT_TTL"),
    authRateLimitMax: positiveInt(env.AUTH_RATE_LIMIT_MAX, 10, "AUTH_RATE_LIMIT_MAX"),
    rateLimitStorage: rateLimitStorage as AppConfig["rateLimitStorage"],
    rateLimitPrefix: env.RATE_LIMIT_PREFIX?.trim() || "conficircle:rl",
    rateLimitFailOpen: parseBoolean(env.RATE_LIMIT_FAIL_OPEN, true),

    trustProxy,

    enableDevMocks: parseBoolean(env.ENABLE_DEV_MOCKS, nodeEnv !== "production"),
  };
}

/** Parsed, typed singleton used by the bootstrap and module wiring. */
export const config = loadConfig();
