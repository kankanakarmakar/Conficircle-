import { ExecutionContext, Injectable } from "@nestjs/common";
import { ThrottlerGuard, ThrottlerRequest } from "@nestjs/throttler";
import { config } from "../config/config";
import { isAuthRateLimitedPath } from "../modules/proxy/routing";
import type { GatewayRequest } from "./jwt-auth.guard";

/**
 * Applies the general API budget everywhere and a stricter budget to
 * public credential/guest endpoints. The tracker prefers the authenticated
 * subject so one user cannot bypass limits by rotating source ports; it
 * falls back to the client IP for anonymous traffic.
 */
@Injectable()
export class GatewayThrottlerGuard extends ThrottlerGuard {
  protected async getTracker(req: Record<string, unknown>): Promise<string> {
    const request = req as unknown as GatewayRequest;
    if (request.authUser?.id) return `user:${request.authUser.id}`;

    // Only trust forwarding headers when a trusted proxy is configured;
    // otherwise a client could rotate X-Forwarded-For to evade limits.
    if (config.trustProxy !== false) {
      const forwarded = request.headers?.["x-forwarded-for"];
      const first = (Array.isArray(forwarded) ? forwarded[0] : forwarded)?.split(",")[0]?.trim();
      if (first) return `ip:${first}`;
    }

    const ip = request.ip || request.socket?.remoteAddress || "unknown";
    return `ip:${ip}`;
  }

  protected generateKey(
    context: ExecutionContext,
    suffix: string,
    name: string,
  ): string {
    const request = context.switchToHttp().getRequest<GatewayRequest>();
    const path = request.path ?? request.url ?? "/";
    const category = isAuthRateLimitedPath(path) ? "auth" : "api";
    return super.generateKey(context, `${suffix}:${category}`, name);
  }

  protected async handleRequest(requestProps: ThrottlerRequest): Promise<boolean> {
    const request = requestProps.context.switchToHttp().getRequest<GatewayRequest>();
    const path = request.path ?? request.url ?? "/";

    if (isAuthRateLimitedPath(path)) {
      return super.handleRequest({
        ...requestProps,
        limit: config.authRateLimitMax,
        ttl: config.authRateLimitTtl,
      });
    }

    return super.handleRequest({
      ...requestProps,
      limit: config.rateLimitMax,
      ttl: config.rateLimitTtl,
    });
  }

  protected async shouldSkip(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<GatewayRequest>();
    const path = request.path ?? request.url ?? "/";
    return path === "/health" || path === "/health/ready";
  }
}
