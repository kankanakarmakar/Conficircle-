import { Module } from "@nestjs/common";
import { loadConfig } from "../../config/config";
import { PrismaService } from "../../prisma/prisma.service";
import { MockWalkthroughRepository } from "./mock-walkthrough.repository";
import { PrismaWalkthroughRepository } from "./prisma-walkthrough.repository";
import { WalkthroughController } from "./walkthrough.controller";
import { WALKTHROUGH_REPOSITORY } from "./walkthrough.repository";
import { WalkthroughService } from "./walkthrough.service";

@Module({
  controllers: [WalkthroughController],
  providers: [
    PrismaService,
    MockWalkthroughRepository,
    PrismaWalkthroughRepository,
    {
      provide: WALKTHROUGH_REPOSITORY,
      inject: [MockWalkthroughRepository, PrismaWalkthroughRepository],
      useFactory: (
        mockRepo: MockWalkthroughRepository,
        prismaRepo: PrismaWalkthroughRepository,
      ) => {
        const cfg = loadConfig();
        return cfg.dataSource === "database" ? prismaRepo : mockRepo;
      },
    },
    WalkthroughService,
  ],
})
export class WalkthroughModule {}
