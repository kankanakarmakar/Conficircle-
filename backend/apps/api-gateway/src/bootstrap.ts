import { ValidationPipe } from "@nestjs/common";
import { DocumentBuilder, SwaggerModule } from "@nestjs/swagger";
import type { NestExpressApplication } from "@nestjs/platform-express";
import type { NextFunction, Request, Response } from "express";
import { config } from "./config/config";
import { CorrelationIdMiddleware } from "./common/correlation-id.middleware";

/**
 * Applies the gateway's HTTP pipeline. It is kept separate from the
 * bootstrap so integration tests exercise exactly the same middleware,
 * validation, CORS and Swagger configuration as production.
 */
export function configureApp(app: NestExpressApplication): void {
  // Correlation IDs must be assigned before body parsing so even
  // payload-limit errors carry an id.
  app.use((req: Request, res: Response, next: NextFunction) =>
    new CorrelationIdMiddleware().use(req, res, next),
  );

  // Reject encoded traversal before Express normalises it into a route.
  // `%2e`/`%2f`/`%5c` are never meaningful in gateway route segments.
  app.use((req: Request, res: Response, next: NextFunction) => {
    const rawPath = (req.originalUrl ?? req.url ?? "").split("?")[0];
    if (/%(2e|2f|5c)/i.test(rawPath)) {
      const correlationId = (req as Request & { correlationId?: string }).correlationId;
      res.status(400).json({
        statusCode: 400,
        message: "Invalid request path",
        error: "Bad Request",
        code: "REQUEST_FAILED",
        correlationId,
        requestId: correlationId,
        timestamp: new Date().toISOString(),
      });
      return;
    }
    next();
  });

  // Explicit payload limits. JSON and form bodies are proxied; raw bodies
  // are supported for binary-safe endpoints.
  app.useBodyParser("json", { limit: config.bodyLimit });
  app.useBodyParser("urlencoded", { extended: true, limit: config.bodyLimit });
  app.useBodyParser("raw", {
    type: ["application/octet-stream", "image/*"],
    limit: config.bodyLimit,
  });

  // Minimal hardening headers (no external dependency required).
  app.use((_req: Request, res: Response, next: NextFunction) => {
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.setHeader("X-Frame-Options", "DENY");
    res.setHeader("Referrer-Policy", "no-referrer");
    next();
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      // The proxy forwards opaque payloads; unknown fields must not be
      // rejected before the owning service can validate them.
      forbidNonWhitelisted: false,
      transform: true,
    }),
  );

  app.disable("x-powered-by");

  const allowedOrigins = new Set(config.corsOrigins);
  app.enableCors({
    origin: (origin, callback) => {
      // Requests without an Origin header are not browser CORS requests.
      if (!origin) return callback(null, true);
      return callback(null, allowedOrigins.has(origin));
    },
    credentials: config.corsCredentials,
    methods: ["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allowedHeaders: [
      "Authorization",
      "Content-Type",
      "Accept",
      "X-Request-Id",
      "Idempotency-Key",
      "X-Guest-Ref",
    ],
    exposedHeaders: ["x-request-id"],
    maxAge: 600,
  });

  const docConfig = new DocumentBuilder()
    .setTitle("ConfCircle API Gateway")
    .setDescription(
      "Public, versioned entry point for the ConfCircle Flutter client. " +
        "Requests under /api/v1 are authenticated at the edge and proxied to the owning " +
        "microservice. The gateway owns no data and performs no domain business logic.",
    )
    .setVersion("1.0.0")
    .addBearerAuth(
      {
        type: "http",
        scheme: "bearer",
        bearerFormat: "JWT",
        name: "Authorization",
        description: "Access token issued by the identity service",
        in: "header",
      },
      "bearer",
    )
    .addTag("Gateway", "Versioned proxy routes (/api/v1/**)")
    .addTag("Health", "Liveness and downstream readiness")
    .addTag("Auth", "Legacy development demo surface (non-production only)")
    .addTag("Content", "Legacy development demo surface (non-production only)")
    .addTag("Assessment", "Legacy development demo surface (non-production only)")
    .addTag("Progress", "Legacy development demo surface (non-production only)")
    .build();

  const document = SwaggerModule.createDocument(app, docConfig);
  SwaggerModule.setup("docs", app, document, {
    customSiteTitle: "ConfCircle API Docs",
    swaggerOptions: {
      persistAuthorization: true,
      displayRequestDuration: true,
      filter: true,
    },
  });
}
