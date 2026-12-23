import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from "@nestjs/common";
import type { Request, Response } from "express";
import { getCorrelationId } from "./correlation-id.middleware";

const ERROR_NAMES: Record<number, string> = {
  400: "Bad Request",
  401: "Unauthorized",
  403: "Forbidden",
  404: "Not Found",
  405: "Method Not Allowed",
  409: "Conflict",
  413: "Payload Too Large",
  415: "Unsupported Media Type",
  422: "Unprocessable Entity",
  429: "Too Many Requests",
  500: "Internal Server Error",
  502: "Bad Gateway",
  503: "Service Unavailable",
  504: "Gateway Timeout",
};

function errorName(status: number): string {
  return ERROR_NAMES[status] ?? (status >= 500 ? "Internal Server Error" : "Error");
}

function stableCode(status: number): string {
  switch (status) {
    case 401:
      return "SESSION_EXPIRED";
    case 403:
      return "FORBIDDEN";
    case 404:
      return "NOT_FOUND";
    case 409:
      return "CONFLICT";
    case 413:
      return "PAYLOAD_TOO_LARGE";
    case 422:
      return "VALIDATION_FAILED";
    case 429:
      return "RATE_LIMITED";
    case 502:
      return "BAD_GATEWAY";
    case 504:
      return "GATEWAY_TIMEOUT";
    default:
      return status >= 500 ? "INTERNAL_ERROR" : "REQUEST_FAILED";
  }
}

interface NormalizedException {
  statusCode: number;
  message: string;
  error: string;
  code: string;
  details?: unknown;
}

function normalize(exception: unknown): NormalizedException {
  if (exception instanceof HttpException) {
    const status = exception.getStatus();
    const body = exception.getResponse();
    let message = exception.message;
    let error = errorName(status);
    let details: unknown;
    let code = stableCode(status);

    if (typeof body === "string") {
      message = body;
    } else if (body && typeof body === "object") {
      const record = body as Record<string, unknown>;
      if (Array.isArray(record.message)) {
        message = record.message.map(String).join("; ");
      } else if (typeof record.message === "string") {
        message = record.message;
      }
      if (typeof record.error === "string" && record.error.length > 0) {
        error = record.error;
      }
      if (typeof record.code === "string" && record.code.length > 0) {
        code = record.code;
      }
      details = record.details;
    }

    return { statusCode: status, message, error, code, details };
  }

  return {
    statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
    message: "Internal server error",
    error: "Internal Server Error",
    code: "INTERNAL_ERROR",
  };
}

/**
 * Normalized error envelope:
 * { statusCode, message, error, code, correlationId, requestId, timestamp }
 *
 * Downstream 4xx/5xx statuses and safe messages are preserved; stack traces,
 * tokens and internal service addresses are never returned.
 */
@Catch()
export class GlobalExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(GlobalExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();
    const correlationId = getCorrelationId(request);

    const normalized = normalize(exception);

    if (normalized.statusCode >= 500) {
      this.logger.error(
        `${request.method} ${request.path} -> ${normalized.statusCode} (${correlationId}): ${normalized.message}`,
      );
    }

    if (response.headersSent) return;

    const retryAfterHeader = response.getHeader("retry-after");
    const retryAfter =
      normalized.statusCode === 429 && retryAfterHeader !== undefined
        ? Number(retryAfterHeader) || String(retryAfterHeader)
        : undefined;

    response.status(normalized.statusCode).json({
      statusCode: normalized.statusCode,
      message: normalized.message,
      error: normalized.error,
      code: normalized.code,
      correlationId,
      requestId: correlationId,
      timestamp: new Date().toISOString(),
      ...(retryAfter !== undefined ? { retryAfter } : {}),
      ...(normalized.details !== undefined ? { details: normalized.details } : {}),
    });
  }
}
