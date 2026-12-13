import { BadRequestException, Injectable, NotFoundException } from "@nestjs/common";
import type { Request } from "express";
import { createLogger, type Logger } from "@conficircle/logger";
import { config, type ServiceName } from "../../config/config";
import { getCorrelationId } from "../../common/correlation-id.middleware";
import {
  UpstreamHttpException,
  UpstreamTimeoutException,
  UpstreamUnavailableException,
} from "../../common/http-exceptions";
import { DOMAIN_TO_SERVICE } from "./routing";
import type { GatewayRequest } from "../../common/jwt-auth.guard";

export interface RelayResult {
  status: number;
  headers: Record<string, string | string[]>;
  body: Buffer;
}

const HOP_BY_HOP = new Set([
  "connection",
  "keep-alive",
  "proxy-authenticate",
  "proxy-authorization",
  "te",
  "trailer",
  "transfer-encoding",
  "upgrade",
]);

/** Client-supplied identity headers are always discarded. */
const BLOCKED_REQUEST_HEADERS = new Set([
  "host",
  "content-length",
  "x-user-id",
  "x-user-role",
  "x-user-email",
  "x-forwarded-user",
  "x-authenticated-user-id",
  "x-authenticated-user-role",
  "x-authenticated-user-email",
  "x-authenticated-user-guest",
]);

const BLOCKED_RESPONSE_HEADERS = new Set([
  ...HOP_BY_HOP,
  "content-length",
  "content-encoding",
  "x-powered-by",
]);

const STATUS_NAMES: Record<number, string> = {
  400: "Bad Request",
  401: "Unauthorized",
  403: "Forbidden",
  404: "Not Found",
  405: "Method Not Allowed",
  409: "Conflict",
  413: "Payload Too Large",
  422: "Unprocessable Entity",
  429: "Too Many Requests",
  500: "Internal Server Error",
  502: "Bad Gateway",
  503: "Service Unavailable",
  504: "Gateway Timeout",
};

function statusName(status: number): string {
  return STATUS_NAMES[status] ?? (status >= 500 ? "Upstream Error" : "Request Failed");
}

function isBlockedRequestHeader(name: string): boolean {
  const lower = name.toLowerCase();
  return (
    HOP_BY_HOP.has(lower) ||
    BLOCKED_REQUEST_HEADERS.has(lower) ||
    lower.startsWith("x-authenticated-") ||
    lower.startsWith("x-internal-") ||
    lower.startsWith("x-gateway-") ||
    lower.startsWith("x-forwarded-")
  );
}

function safePath(path: string): string {
  let decoded: string;
  try {
    decoded = decodeURIComponent(path);
  } catch {
    throw new BadRequestException("Invalid request path");
  }
  if (
    decoded.includes("\0") ||
    decoded.includes("\\") ||
    decoded.split("/").some((segment) => segment === ".." || segment === ".") ||
    /%(2e|2f|5c)/i.test(path)
  ) {
    throw new BadRequestException("Invalid request path");
  }
  return path;
}

@Injectable()
export class ProxyService {
  private readonly logger: Logger = createLogger({
    service: "api-gateway",
    level: config.logLevel,
  });

  resolveService(domain: string): ServiceName {
    const service = DOMAIN_TO_SERVICE[domain];
    if (!service) {
      throw new NotFoundException("Unknown API route");
    }
    return service;
  }

  async forward(request: GatewayRequest, domain: string): Promise<RelayResult> {
    const service = this.resolveService(domain);
    const baseUrl = config.serviceUrls[service];
    const correlationId = getCorrelationId(request);

    const path = safePath(request.path ?? request.url ?? "/");
    const relativePath = path.replace(/^\/api\/v1/, "") || "/";
    const queryIndex = (request.originalUrl ?? request.url ?? "").indexOf("?");
    const rawQuery = queryIndex >= 0 ? (request.originalUrl ?? request.url).slice(queryIndex) : "";

    const targetUrl = `${baseUrl}${relativePath}${rawQuery}`;
    // Defence in depth: the computed target must stay on the configured origin.
    const parsedTarget = new URL(targetUrl);
    const parsedBase = new URL(baseUrl);
    if (parsedTarget.origin !== parsedBase.origin) {
      throw new NotFoundException("Unknown API route");
    }

    const headers = this.buildRequestHeaders(request, correlationId);
    const body = this.serializeBody(request);
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), config.requestTimeoutMs);

    let upstream: Response;
    try {
      upstream = await fetch(parsedTarget, {
        method: request.method,
        headers,
        body,
        redirect: "manual",
        signal: controller.signal,
      });
    } catch (error) {
      const aborted =
        controller.signal.aborted ||
        (error instanceof Error && (error.name === "AbortError" || error.name === "TimeoutError"));

      if (aborted) {
        this.logger.warn("upstream timeout", {
          upstream: service,
          path: relativePath,
          correlationId,
        });
        throw new UpstreamTimeoutException();
      }

      this.logger.error("upstream connection failed", {
        upstream: service,
        path: relativePath,
        correlationId,
        error: error instanceof Error ? error.message : String(error),
      });
      throw new UpstreamUnavailableException();
    } finally {
      clearTimeout(timer);
    }

    const responseBody =
      request.method === "HEAD" || upstream.status === 204 || upstream.status === 304
        ? Buffer.alloc(0)
        : Buffer.from(await upstream.arrayBuffer());

    if (upstream.status >= 400) {
      throw this.toUpstreamException(upstream.status, responseBody, service, relativePath);
    }

    return {
      status: upstream.status,
      headers: this.copyResponseHeaders(upstream),
      body: responseBody,
    };
  }

  private buildRequestHeaders(request: Request, correlationId: string): Headers {
    const headers = new Headers();

    for (const [name, value] of Object.entries(request.headers)) {
      if (value === undefined) continue;
      if (isBlockedRequestHeader(name)) continue;
      if (name.toLowerCase() === "x-request-id") continue;
      if (Array.isArray(value)) {
        for (const item of value) headers.append(name, item);
      } else {
        headers.set(name, value);
      }
    }

    headers.set("x-request-id", correlationId);

    const user = (request as GatewayRequest).authUser;
    if (user) {
      headers.set("x-authenticated-user-id", user.id);
      headers.set("x-authenticated-user-role", user.role);
      headers.set("x-authenticated-user-guest", user.isGuest ? "true" : "false");
      if (user.email) headers.set("x-authenticated-user-email", user.email);
    }

    const ip = request.ip ?? request.socket?.remoteAddress;
    if (ip) headers.set("x-forwarded-for", ip);
    if (request.protocol) headers.set("x-forwarded-proto", request.protocol);
    const host = request.headers.host;
    if (typeof host === "string") headers.set("x-forwarded-host", host);

    return headers;
  }

  private serializeBody(request: Request): BodyInit | undefined {
    if (["GET", "HEAD"].includes(request.method.toUpperCase())) return undefined;

    const body = (request as Request & { body?: unknown }).body;
    if (body === undefined || body === null) return undefined;
    if (Buffer.isBuffer(body)) return body;
    if (typeof body === "string") return body;

    const contentType = String(request.headers["content-type"] ?? "").toLowerCase();
    if (contentType.includes("application/x-www-form-urlencoded") && typeof body === "object") {
      const params = new URLSearchParams();
      for (const [key, value] of Object.entries(body as Record<string, unknown>)) {
        if (Array.isArray(value)) {
          for (const item of value) params.append(key, String(item));
        } else if (value !== undefined && value !== null) {
          params.append(key, String(value));
        }
      }
      return params.toString();
    }

    return JSON.stringify(body);
  }

  private copyResponseHeaders(upstream: Response): Record<string, string | string[]> {
    const result: Record<string, string | string[]> = {};

    upstream.headers.forEach((value, name) => {
      const lower = name.toLowerCase();
      if (BLOCKED_RESPONSE_HEADERS.has(lower)) return;
      if (lower.startsWith("access-control-")) return;
      if (lower === "x-request-id") return;
      result[name] = value;
    });

    // Multiple Set-Cookie headers must not be folded into one string.
    const getSetCookie = (upstream.headers as Headers & { getSetCookie?: () => string[] })
      .getSetCookie;
    if (typeof getSetCookie === "function") {
      const cookies = getSetCookie.call(upstream.headers);
      if (cookies.length > 0) result["set-cookie"] = cookies;
      else delete result["set-cookie"];
    }

    return result;
  }

  private toUpstreamException(
    status: number,
    body: Buffer,
    service: ServiceName,
    path: string,
  ): UpstreamHttpException {
    const text = body.toString("utf8").slice(0, 8_000);
    let message = statusName(status);
    let details: unknown;

    if (text) {
      try {
        const parsed = JSON.parse(text) as Record<string, unknown>;
        if (Array.isArray(parsed.message)) {
          message = parsed.message.map(String).join("; ");
        } else if (typeof parsed.message === "string" && parsed.message.trim()) {
          message = parsed.message.trim().slice(0, 1_000);
        }
        if (parsed.details !== undefined) details = parsed.details;
      } catch {
        // Non-JSON downstream bodies are not echoed verbatim.
        message = statusName(status);
      }
    }

    if (status >= 500) {
      this.logger.warn("upstream error response", {
        upstream: service,
        path,
        status,
      });
    }

    return new UpstreamHttpException(status, message, statusName(status), details);
  }
}
