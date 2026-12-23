import { Test } from "@nestjs/testing";
import { INestApplication } from "@nestjs/common";
import request from "supertest";
import http from "http";
import type { AddressInfo } from "net";

process.env.NODE_ENV = "test";
process.env.JWT_SECRET = "test-gateway-rate-limit-secret";
process.env.ENABLE_DEV_MOCKS = "false";
process.env.REQUEST_TIMEOUT_MS = "1000";
process.env.RATE_LIMIT_TTL = "60000";
process.env.RATE_LIMIT_MAX = "3";
process.env.AUTH_RATE_LIMIT_TTL = "60000";
process.env.AUTH_RATE_LIMIT_MAX = "2";

describe("API Gateway rate limiting", () => {
  let app: INestApplication;
  let upstream: http.Server;

  beforeAll(async () => {
    upstream = http.createServer((_req, res) => {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ ok: true }));
    });
    await new Promise<void>((resolve) => upstream.listen(0, "127.0.0.1", resolve));
    const port = (upstream.address() as AddressInfo).port;
    const base = `http://127.0.0.1:${port}`;

    process.env.IDENTITY_SERVICE_URL = base;
    process.env.CONTENT_SERVICE_URL = base;
    process.env.ASSESSMENT_SERVICE_URL = base;
    process.env.PROGRESS_SERVICE_URL = base;

    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { AppModule } = require("../src/app.module") as typeof import("../src/app.module");
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { configureApp } = require("../src/bootstrap") as typeof import("../src/bootstrap");
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app as never);
    await app.init();
  });

  afterAll(async () => {
    await app?.close();
    upstream.closeAllConnections?.();
    await new Promise<void>((resolve) => upstream.close(() => resolve()));
  });

  it("returns 429 after the general API budget", async () => {
    await request(app.getHttpServer()).get("/api/v1/topics").expect(200);
    await request(app.getHttpServer()).get("/api/v1/questions").expect(200);
    await request(app.getHttpServer()).get("/api/v1/resources").expect(200);

    const blocked = await request(app.getHttpServer()).get("/api/v1/assessments").expect(429);
    expect(blocked.body).toMatchObject({
      statusCode: 429,
      error: "Too Many Requests",
    });
    expect(blocked.body.correlationId).toEqual(expect.any(String));
  });

  it("uses a separate, stricter budget for auth endpoints", async () => {
    const attempt = () => request(app.getHttpServer()).post("/api/v1/auth/login").send({});

    await attempt().expect(200);
    await attempt().expect(200);
    const blocked = await attempt().expect(429);

    expect(blocked.body.code).toBe("RATE_LIMITED");
    expect(blocked.body.retryAfter ?? blocked.headers["retry-after"]).toBeDefined();
  });

  it("never throttles /health even after the caller exceeds API limits", async () => {
    await request(app.getHttpServer()).get("/health").expect(200);
    await request(app.getHttpServer()).get("/health").expect(200);
  });
});
