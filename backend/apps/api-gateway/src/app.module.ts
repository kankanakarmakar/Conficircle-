import { Module, type Type } from "@nestjs/common";
import { APP_FILTER, APP_GUARD } from "@nestjs/core";
import { JwtModule } from "@nestjs/jwt";
import { ThrottlerModule } from "@nestjs/throttler";
import { config } from "./config/config";
import { HealthModule } from "./health/health.module";
import { ProxyModule } from "./modules/proxy/proxy.module";
import { JwtAuthGuard } from "./common/jwt-auth.guard";
import { GatewayThrottlerGuard } from "./common/gateway-throttler.guard";
import { RedisThrottlerStorage } from "./common/redis-throttler.storage";
import { GlobalExceptionFilter } from "./common/global-exception.filter";
import { PublisherModule } from "./messaging/publisher/publisher.module";
import { ConsumerModule } from "./messaging/consumer/consumer.module";
import { RabbitModule } from "./messaging/rabbit.module";
import { RabbitMQService } from "./messaging/rabbitmq.service";

// Legacy in-memory demo controllers (`/v1/*`). They are mounted only in
// non-production environments so the Flutter UI can be exercised before
// the domain services expose their real endpoints.
import { AuthModule } from "./modules/auth/auth.module";
import { GuestModule } from "./modules/guest/guest.module";
import { QuicktipsModule } from "./modules/quicktips/quicktips.module";
import { DiscoveryModule } from "./modules/discovery/discovery.module";
import { QuestionsModule } from "./modules/questions/questions.module";
import { ProblemProfileModule } from "./modules/problem-profile/problem-profile.module";
import { ContentModule } from "./modules/content/content.module";
import { AssessmentModule } from "./modules/assessment/assessment.module";
import { ProgressModule } from "./modules/progress/progress.module";

const rabbitService = new RabbitMQService(
  config.rabbitUrl,
  "conficircle.api-gateway",
  config.logLevel,
);

const devMockModules: Type<unknown>[] = config.enableDevMocks
  ? [
      AuthModule,
      GuestModule,
      QuicktipsModule,
      DiscoveryModule,
      QuestionsModule,
      ProblemProfileModule,
      ContentModule,
      AssessmentModule,
      ProgressModule,
    ]
  : [];

@Module({
  imports: [
    ThrottlerModule.forRoot({
      throttlers: [
        {
          name: "default",
          ttl: config.rateLimitTtl,
          limit: config.rateLimitMax,
        },
      ],
      ...(config.rateLimitStorage === "redis"
        ? {
            storage: new RedisThrottlerStorage({
              redisUrl: config.redisUrl,
              keyPrefix: config.rateLimitPrefix,
              failOpen: config.rateLimitFailOpen,
            }),
          }
        : {}),
    }),
    JwtModule.register({
      secret: config.jwtPublicKey ?? config.jwtSecret,
      signOptions: { algorithm: config.jwtAlgorithm as never },
    }),
    HealthModule,
    ProxyModule,
    PublisherModule,
    ConsumerModule,
    RabbitModule.forRoot(rabbitService),
    ...devMockModules,
  ],
  providers: [
    // Authentication runs before throttling so limits can key on the user.
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: GatewayThrottlerGuard },
    { provide: APP_FILTER, useClass: GlobalExceptionFilter },
  ],
})
export class AppModule {}
