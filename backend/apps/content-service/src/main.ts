import { NestFactory } from "@nestjs/core";
import { NestExpressApplication } from "@nestjs/platform-express";
import { ValidationPipe, Logger as NestLogger } from "@nestjs/common";
import { DocumentBuilder, SwaggerModule } from "@nestjs/swagger";
import { config } from "./config/config";
import { createLogger, asNestLoggerService } from "@conficircle/logger";
import { AppModule } from "./app.module";

const nestLogger = new NestLogger("conficircle.content-service");

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    logger: asNestLoggerService(
      createLogger({ service: "content-service", level: config.logLevel }),
    ),
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );

  const swaggerConfig = new DocumentBuilder()
    .setTitle("ConfCircle Content Service API")
    .setDescription(
      "API documentation for the ConfCircle Content Service covering health checks and walkthrough content endpoints.",
    )
    .setVersion("0.1.0")
    .build();

  const swaggerDocument = SwaggerModule.createDocument(app, swaggerConfig);
  SwaggerModule.setup("api/docs", app, swaggerDocument, {
    customSiteTitle: "ConfCircle Content Service API",
  });

  app.enableShutdownHooks();

  await app.listen(config.port, "0.0.0.0");
  nestLogger.log(`conficircle.content-service listening on port ${config.port}`);
}

void bootstrap().catch((err) => {
  nestLogger.error("Bootstrap failed", String(err));
  process.exit(1);
});
