import { Test } from "@nestjs/testing";
import {
  INestApplication,
  ServiceUnavailableException,
  ValidationPipe,
} from "@nestjs/common";
import { PrismaClient } from "@prisma/client";
import request from "supertest";
import { AppModule } from "../src/app.module";
import { PrismaWalkthroughRepository } from "../src/modules/walkthrough/prisma-walkthrough.repository";
import { PrismaService } from "../src/prisma/prisma.service";
import { seedWorkbookData } from "../prisma/seed";
import { verifyWorkbookDatabase } from "../prisma/verify";

describe("content-service database mode error handling", () => {
  it("does not silently fall back to mock data when database query fails", async () => {
    const failingPrisma = {
      level1LifeArea: {
        findMany: jest.fn().mockRejectedValue(new Error("ECONNREFUSED")),
      },
    } as unknown as PrismaService;

    const repo = new PrismaWalkthroughRepository(failingPrisma);
    await expect(repo.getLifeAreas()).rejects.toBeInstanceOf(
      ServiceUnavailableException,
    );
  });
});

const localDbUrl = process.env.TEST_CONTENT_DATABASE_URL;
const describeWithDb = localDbUrl ? describe : describe.skip;

describeWithDb("content-service PostgreSQL seed, verify, and DATA_SOURCE=database API", () => {
  let prisma: PrismaClient;
  let app: INestApplication;
  const prevDataSource = process.env.DATA_SOURCE;
  const prevDbUrl = process.env.CONTENT_DATABASE_URL;

  beforeAll(async () => {
    process.env.CONTENT_DATABASE_URL = localDbUrl;
    process.env.DATA_SOURCE = "database";

    prisma = new PrismaClient({ datasources: { db: { url: localDbUrl } } });
    await prisma.$connect();

    // First seed (creates or skips existing records)
    await seedWorkbookData(prisma);

    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();
  });

  afterAll(async () => {
    await app?.close();
    await prisma?.$disconnect();
    if (prevDataSource === undefined) {
      delete process.env.DATA_SOURCE;
    } else {
      process.env.DATA_SOURCE = prevDataSource;
    }
    if (prevDbUrl === undefined) {
      delete process.env.CONTENT_DATABASE_URL;
    } else {
      process.env.CONTENT_DATABASE_URL = prevDbUrl;
    }
  });

  it("is idempotent on repeated seed runs", async () => {
    const secondRun = await seedWorkbookData(prisma);
    for (const table of secondRun.tables) {
      expect(table.created).toBe(0);
      expect(table.updated).toBe(0);
      expect(table.failed).toBe(0);
      expect(table.skipped).toBe(table.sourceRecords);
    }
  });

  it("passes full database verification with zero missing codes or integrity errors", async () => {
    const report = await verifyWorkbookDatabase(prisma);
    expect(report.ok).toBe(true);
    expect(report.integrityErrors).toEqual([]);
    for (const table of report.tables) {
      expect(table.ok).toBe(true);
      expect(table.missingCodes).toEqual([]);
    }
  });

  it("serves identical walkthrough hierarchy, questions, resources, and action plans from PostgreSQL", async () => {
    const lifeAreas = await request(app.getHttpServer())
      .get("/life-areas")
      .expect(200);
    expect(lifeAreas.body.data[0]).toMatchObject({
      id: "L1-001",
      name: "Work & Career",
    });

    const problems = await request(app.getHttpServer())
      .get("/problem-areas/L3-001/problems")
      .expect(200);
    expect(problems.body.data.map((r: { id: string }) => r.id)).toEqual([
      "P001",
      "P002",
    ]);

    const goals = await request(app.getHttpServer())
      .get("/problems/P002/goals")
      .expect(200);
    expect(goals.body.data.map((r: { goalSlot: number }) => r.goalSlot)).toEqual([
      1, 2, 3,
    ]);

    const questions = await request(app.getHttpServer())
      .get("/problem-goals/L4G-P002-01/questions")
      .expect(200);
    expect(questions.body.data).toHaveLength(3);
    expect(questions.body.data[0].options).toHaveLength(4);
    const serialized = JSON.stringify(questions.body);
    expect(serialized).not.toContain("bestOptionKey");
    expect(serialized).not.toContain("rightAnswerMessage");
    expect(serialized).not.toContain("wrongAnswerMessage");

    const videos = await request(app.getHttpServer())
      .get("/resources?type=video")
      .expect(200);
    expect(videos.body.data).toHaveLength(15);
    expect(
      videos.body.data.every(
        (r: { type: string; video?: { thumbnail?: { id: string } } }) =>
          r.type === "VIDEO" && Boolean(r.video?.thumbnail?.id),
      ),
    ).toBe(true);

    const actionPlan = await request(app.getHttpServer())
      .get("/action-plans/APT-P002-01")
      .expect(200);
    expect(actionPlan.body.data).toMatchObject({
      id: "APT-P002-01",
      problemGoalId: "L4G-P002-01",
      beforeActionImageResourceId: "IMG-P002-AP01-BEFORE",
      taskSavedWithReminderMessage:
        "Your opening rehearsal task and reminder are saved.",
    });

    await request(app.getHttpServer()).get("/problems/unknown").expect(404);
    await request(app.getHttpServer()).get("/resources?type=unknown").expect(400);
  });
});
