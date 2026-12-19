import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import type { Request } from "express";
import { config } from "../config/config";
import type { AccessTokenPayload, AuthenticatedUser } from "../auth/access-token-payload";
import { IS_PUBLIC_KEY } from "./decorators/public.decorator";
import { IS_OPTIONAL_AUTH_KEY } from "./decorators/optional-auth.decorator";
import { isOptionalAuthApiPath, isPublicApiPath } from "../modules/proxy/routing";

export interface GatewayRequest extends Request {
  correlationId?: string;
  authUser?: AuthenticatedUser;
  user?: AuthenticatedUser;
}

const BEARER = /^Bearer\s+([^\s]+)$/i;

/**
 * Verifies identity-service access tokens at the edge.
 *
 * Security rules:
 * - only the signed token payload is trusted (never client identity headers)
 * - signature, expiration, issuer and audience (when configured) are checked
 * - "alg: none" and unsupported algorithms are rejected
 * - the gateway does not mint or refresh tokens
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(private readonly jwtService: JwtService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<GatewayRequest>();
    const path = request.path ?? request.url ?? "/";

    // The legacy `/v1/*` demo controllers are development-only and are
    // intentionally outside the versioned production surface.
    if (!path.startsWith("/api/v1")) return true;

    const isPublic =
      Reflect.getMetadata(IS_PUBLIC_KEY, context.getHandler()) ??
      Reflect.getMetadata(IS_PUBLIC_KEY, context.getClass()) ??
      isPublicApiPath(path);
    if (isPublic) return true;

    const optional =
      Reflect.getMetadata(IS_OPTIONAL_AUTH_KEY, context.getHandler()) ??
      Reflect.getMetadata(IS_OPTIONAL_AUTH_KEY, context.getClass()) ??
      isOptionalAuthApiPath(request.method, path);

    const token = this.extractBearerToken(request);
    if (!token) {
      if (optional) return true;
      throw new UnauthorizedException("Authentication required");
    }

    let payload: AccessTokenPayload;
    try {
      payload = await this.jwtService.verifyAsync<AccessTokenPayload>(token, {
        algorithms: [config.jwtAlgorithm as never],
        issuer: config.jwtIssuer,
        audience: config.jwtAudience,
      });
    } catch {
      // Never include the token or library error details in the response.
      throw new UnauthorizedException("Invalid or expired access token");
    }

    if (!payload || typeof payload.sub !== "string" || payload.sub.length === 0) {
      throw new UnauthorizedException("Invalid access token subject");
    }

    const user: AuthenticatedUser = {
      id: payload.sub,
      role: typeof payload.role === "string" && payload.role.length > 0 ? payload.role : "user",
      email: typeof payload.email === "string" ? payload.email : undefined,
      isGuest: payload.isGuest === true,
    };

    request.authUser = user;
    request.user = user;
    return true;
  }

  private extractBearerToken(request: Request): string | undefined {
    const header = request.headers.authorization;
    if (typeof header !== "string") return undefined;
    const match = BEARER.exec(header);
    return match?.[1];
  }
}
