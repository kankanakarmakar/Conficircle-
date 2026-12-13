import type { ServiceName } from "../../config/config";

/**
 * Public gateway domains mapped to the service that owns them.
 * Only domains listed here can be proxied; there is no generic
 * "proxy to arbitrary host" behaviour.
 */
export const DOMAIN_TO_SERVICE: Readonly<Record<string, ServiceName>> = Object.freeze({
  auth: "identity",
  users: "identity",
  guest: "identity",

  topics: "content",
  questions: "content",
  resources: "content",
  "life-areas": "content",
  "need-dimensions": "content",
  "problem-areas": "content",
  problems: "content",
  goals: "content",
  "problem-goals": "content",
  "action-plans": "content",
  quicktips: "content",

  assessments: "assessment",

  progress: "progress",
  dashboard: "progress",
});

/** Paths that are intentionally unauthenticated. */
const PUBLIC_EXACT = new Set(["/api/v1/auth/login", "/api/v1/auth/register", "/api/v1/auth/refresh"]);

export function isPublicApiPath(path: string): boolean {
  const normalized = path.replace(/\/+$/, "") || "/";
  if (PUBLIC_EXACT.has(normalized)) return true;
  // Guest sessions are anonymous by definition.
  return normalized === "/api/v1/guest" || normalized.startsWith("/api/v1/guest/");
}

/**
 * Read-only content discovery is useful before login. A token, when
 * supplied, must still verify successfully.
 */
export function isOptionalAuthApiPath(method: string, path: string): boolean {
  if (method.toUpperCase() !== "GET") return false;
  return /^\/api\/v1\/(topics|questions|resources|life-areas|need-dimensions|problem-areas|problems|goals|problem-goals|action-plans|assessments)(\/|$)/i.test(
    path,
  );
}

export function isAuthRateLimitedPath(path: string): boolean {
  return /^\/api\/v1\/(auth\/(login|register|refresh)|guest)(\/|$)/i.test(path);
}
