import { Test } from "@nestjs/testing";
import { INestApplication, ValidationPipe } from "@nestjs/common";
import request from "supertest";
import { AppModule } from "../src/app.module";

describe("content-service walkthrough API", () => {
  let app: INestApplication;

  beforeAll(async () => {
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
  });

  it("returns ordered hierarchy and goal mappings", async () => {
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
    expect(problems.body.data.map((record: { id: string }) => record.id)).toEqual([
      "P001",
      "P002",
    ]);

    const goals = await request(app.getHttpServer())
      .get("/problems/P002/goals")
      .expect(200);
    expect(goals.body.data.map((record: { goalSlot: number }) => record.goalSlot)).toEqual([
      1,
      2,
      3,
    ]);
  });

  it("omits answer keys and feedback from public question responses", async () => {
    const response = await request(app.getHttpServer())
      .get("/problem-goals/L4G-P002-01/questions")
      .expect(200);

    expect(response.body.data).toHaveLength(3);
    expect(response.body.data[0].options).toHaveLength(4);
    const serialized = JSON.stringify(response.body);
    expect(serialized).not.toContain("bestOptionKey");
    expect(serialized).not.toContain("rightAnswerMessage");
    expect(serialized).not.toContain("wrongAnswerMessage");
  });

  it("filters resources by type and returns action-plan completion copy", async () => {
    const videos = await request(app.getHttpServer())
      .get("/resources?type=video")
      .expect(200);
    expect(videos.body.data.length).toBeGreaterThan(0);
    expect(videos.body.data.every((resource: { type: string }) => resource.type === "VIDEO")).toBe(
      true,
    );

    const actionPlan = await request(app.getHttpServer())
      .get("/action-plans/APT-P002-01")
      .expect(200);
    expect(actionPlan.body.data).toMatchObject({
      id: "APT-P002-01",
      taskSavedWithReminderMessage: "Your opening rehearsal task and reminder are saved.",
    });
  });

  it("returns clear client errors for unknown records and resource types", async () => {
    await request(app.getHttpServer()).get("/problems/unknown").expect(404);
    await request(app.getHttpServer()).get("/resources?type=unknown").expect(400);
  });
});
