import { NestFactory } from "@nestjs/core";
import { NestExpressApplication } from "@nestjs/platform-express";
import { Logger as NestLogger } from "@nestjs/common";
import { config } from "./config/config";
import { createLogger, asNestLoggerService } from "@conficircle/logger";
import { AppModule } from "./app.module";
import { configureApp } from "./bootstrap";

const nestLogger = new NestLogger("conficircle.api-gateway");

async function bootstrap(): Promise<void> {
  const logger = createLogger({ service: "api-gateway", level: config.logLevel });

  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    bodyParser: false,
    logger: asNestLoggerService(logger),
  });

  if (config.trustProxy !== false) {
    app.set("trust proxy", config.trustProxy);
  }

  configureApp(app);

  if (config.jwtUsingDevFallback) {
    logger.warn(
      "JWT_SECRET is not set; using the well-known development secret. Set JWT_SECRET before any shared deployment",
    );
  }
  if (config.nodeEnv === "production" && config.rateLimitStorage === "memory") {
    logger.warn(
      "Rate limiting uses in-process memory; configure a shared store before running multiple gateway replicas",
    );
  }
  if (config.enableDevMocks) {
    logger.warn("Legacy in-memory demo controllers are enabled under /v1 (development only)");
  }

  app.enableShutdownHooks();
  await app.listen(config.port, "0.0.0.0");
  nestLogger.log(`api-gateway listening on port ${config.port}, swagger at /docs`);
}

void bootstrap().catch((err) => {
  nestLogger.error("Bootstrap failed", String(err));
  process.exit(1);
});
