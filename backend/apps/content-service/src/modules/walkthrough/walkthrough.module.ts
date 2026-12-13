import { Module } from "@nestjs/common";
import { WalkthroughController } from "./walkthrough.controller";
import { WalkthroughService } from "./walkthrough.service";

@Module({
  controllers: [WalkthroughController],
  providers: [WalkthroughService],
})
export class WalkthroughModule {}
