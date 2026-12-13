import { Injectable, NestMiddleware } from "@nestjs/common";
import type { NextFunction, Request, Response } from "express";
import { randomUUID } from "crypto";

const SAFE_REQUEST_ID = /^[A-Za-z0-9._:-]{8,128}$/;

/**
 * Ensures every request has a correlation id.
 *
 * An inbound x-request-id is accepted only when it matches a conservative
 * character set/length (prevents header injection and log forging);
 * otherwise a UUID is generated. The id is echoed in the response and is
 * available to the exception filter and proxy service.
 */
@Injectable()
export class CorrelationIdMiddleware implements NestMiddleware {
  use(req: Request, res: Response, next: NextFunction): void {
    const incoming = req.headers["x-request-id"];
    const candidate = Array.isArray(incoming) ? incoming[0] : incoming;
    const correlationId =
      typeof candidate === "string" && SAFE_REQUEST_ID.test(candidate) ? candidate : randomUUID();

    (req as Request & { correlationId: string }).correlationId = correlationId;
    res.setHeader("x-request-id", correlationId);
    next();
  }
}

export function getCorrelationId(req: Request): string {
  return (req as Request & { correlationId?: string }).correlationId ?? randomUUID();
}
