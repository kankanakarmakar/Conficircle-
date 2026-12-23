import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from "@nestjs/common";
import { PrismaClient } from "@prisma/client";
import { loadConfig } from "../config/config";

@Injectable()
export class PrismaService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  private readonly logger = new Logger(PrismaService.name);
  private connected = false;

  async onModuleInit(): Promise<void> {
    const cfg = loadConfig();
    if (cfg.dataSource !== "database") {
      return;
    }
    if (!process.env.CONTENT_DATABASE_URL) {
      throw new Error(
        "DATA_SOURCE=database requires CONTENT_DATABASE_URL to be set.",
      );
    }
    await this.$connect();
    this.connected = true;
    this.logger.log("Connected to PostgreSQL via Prisma (DATA_SOURCE=database)");
  }

  async onModuleDestroy(): Promise<void> {
    if (this.connected) {
      await this.$disconnect();
      this.connected = false;
    }
  }
}
