import { HttpException } from "@nestjs/common";

/**
 * Carries a downstream HTTP status/message through the gateway so the
 * global filter can preserve 4xx/5xx semantics instead of flattening
 * every failure to 500.
 */
export class UpstreamHttpException extends HttpException {
  constructor(
    statusCode: number,
    message: string,
    error: string,
    details?: unknown,
  ) {
    super({ statusCode, message, error, details }, statusCode);
  }
}

export class UpstreamUnavailableException extends HttpException {
  constructor(message = "Downstream service unavailable") {
    super({ statusCode: 502, message, error: "Bad Gateway" }, 502);
  }
}

export class UpstreamTimeoutException extends HttpException {
  constructor(message = "Downstream service timed out") {
    super({ statusCode: 504, message, error: "Gateway Timeout" }, 504);
  }
}
