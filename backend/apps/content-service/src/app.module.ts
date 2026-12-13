import { Module } from "@nestjs/common";
import { config } from "./config/config";
import { HealthModule } from "./health/health.module";
import { PublisherModule } from "./messaging/publisher/publisher.module";
import { ConsumerModule } from "./messaging/consumer/consumer.module";
import { RabbitMQService } from "./messaging/rabbitmq.service";
import { RabbitModule } from "./messaging/rabbit.module";
import { WalkthroughModule } from "./modules/walkthrough/walkthrough.module";

const rabbitService = new RabbitMQService(config.rabbitUrl, "conficircle.content-service", config.logLevel);

@Module({
  imports: [HealthModule, WalkthroughModule, PublisherModule, ConsumerModule, RabbitModule.forRoot(rabbitService)],
})
export class AppModule {}
