import { Test } from "@nestjs/testing";
import { INestApplication } from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import request from "supertest";
import http from "http";
import type { AddressInfo } from "net";

const JWT_SECRET = "test-gateway-jwt-secret-with-enough-length";

// Configuration is read once at module load; set it before requiring AppModule.
process.env.NODE_ENV = "test";
process.env.JWT_SECRET = JWT_SECRET;
process.env.ENABLE_DEV_MOCKS = "false";
process.env.REQUEST_TIMEOUT_MS = "200";
process.env.RATE_LIMIT_MAX = "1000";
process.env.AUTH_RATE_LIMIT_MAX = "1000";
process.env.CORS_ORIGINS = "http://localhost:5173";

interface EchoBody {
  method: string;
  url: string;
  headers: Record<string, string | string[] | undefined>;
  body: string;
}

describe("ConfCircle API Gateway (versioned proxy)", () => {
  let app: INestApplication;
  let upstream: http.Server;
  let upstreamPort: number;
  let deadPort: number;
  const jwt = new JwtService({ secret: JWT_SECRET });

  const validToken = jwt.sign({ sub: "user-1", role: "admin", email: "user@example.com" });
  const expiredToken = jwt.sign({ sub: "user-1" }, { expiresIn: "-10s" });
  const wrongSignatureToken = new JwtService({ secret: "a-different-secret" }).sign({
    sub: "user-1",
  });

  beforeAll(async () => {
    upstream = http.createServer((req, res) => {
      const chunks: Buffer[] = [];
      req.on("data", (chunk: Buffer) => chunks.push(chunk));
      req.on("end", () => {
        const rawBody = Buffer.concat(chunks).toString("utf8");
        const url = req.url ?? "/";

        if (url.includes("/slow")) {
          setTimeout(() => {
            res.writeHead(200, { "content-type": "application/json" });
            res.end(JSON.stringify({ slow: true }));
          }, 1_000);
          return;
        }
        if (url.includes("/boom")) {
          res.writeHead(500, { "content-type": "application/json" });
          res.end(JSON.stringify({ statusCode: 500, message: "downstream exploded" }));
          return;
        }
        if (url.includes("/missing")) {
          res.writeHead(404, { "content-type": "application/json" });
          res.end(JSON.stringify({ statusCode: 404, message: "User not found" }));
          return;
        }
        if (url.endsWith("/health")) {
          res.writeHead(200, { "content-type": "application/json" });
          res.end(JSON.stringify({ status: "ok" }));
          return;
        }

        res.writeHead(200, { "content-type": "application/json", "x-upstream": "mock" });
        res.end(
          JSON.stringify({
            method: req.method ?? "GET",
            url,
            headers: req.headers,
            body: rawBody,
          } satisfies EchoBody),
        );
      });
    });

    await new Promise<void>((resolve) => upstream.listen(0, "127.0.0.1", resolve));
    upstreamPort = (upstream.address() as AddressInfo).port;

    // Reserve then release a port so we know nothing is listening there.
    const probe = http.createServer();
    await new Promise<void>((resolve) => probe.listen(0, "127.0.0.1", resolve));
    deadPort = (probe.address() as AddressInfo).port;
    await new Promise<void>((resolve) => probe.close(() => resolve()));

    const base = `http://127.0.0.1:${upstreamPort}`;
    process.env.IDENTITY_SERVICE_URL = `${base}/identity`;
    process.env.CONTENT_SERVICE_URL = `${base}/content`;
    process.env.ASSESSMENT_SERVICE_URL = `${base}/assessment`;
    process.env.PROGRESS_SERVICE_URL = `http://127.0.0.1:${deadPort}`;

    // Loaded after the environment above is applied: config is read at
    // module load, and this test file has its own Jest module registry.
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

  const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });

  describe("public and protected routes", () => {
    it("allows public login without a token", async () => {
      const res = await request(app.getHttpServer())
        .post("/api/v1/auth/login")
        .send({ email: "demo@example.com", password: "password123" })
        .expect(200);

      expect(res.body.url).toBe("/identity/auth/login");
    });

    it("rejects a protected route without a token", async () => {
      const res = await request(app.getHttpServer()).get("/api/v1/users/me").expect(401);
      expect(res.body.statusCode).toBe(401);
      expect(res.body.message).toBe("Authentication required");
    });

    it("rejects an invalid token", async () => {
      await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set("Authorization", "Bearer not-a-jwt")
        .expect(401);
    });

    it("rejects an expired token", async () => {
      await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set(bearer(expiredToken))
        .expect(401);
    });

    it("rejects a token signed with the wrong secret", async () => {
      await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set(bearer(wrongSignatureToken))
        .expect(401);
    });

    it("accepts a valid token and injects verified identity headers", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set(bearer(validToken))
        .expect(200);

      const body = res.body as EchoBody;
      expect(body.headers["x-authenticated-user-id"]).toBe("user-1");
      expect(body.headers["x-authenticated-user-role"]).toBe("admin");
      expect(body.headers["x-authenticated-user-email"]).toBe("user@example.com");
      expect(body.headers["x-authenticated-user-guest"]).toBe("false");
    });

    it("prevents spoofing of trusted identity headers", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set(bearer(validToken))
        .set("x-authenticated-user-id", "attacker")
        .set("x-user-role", "superadmin")
        .expect(200);

      const body = res.body as EchoBody;
      expect(body.headers["x-authenticated-user-id"]).toBe("user-1");
      expect(body.headers["x-user-role"]).toBeUndefined();
    });

    it("does not allow an unauthenticated request to use spoofed identity headers", async () => {
      await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set("x-authenticated-user-id", "attacker")
        .expect(401);
    });

    it("allows optional auth on public content reads", async () => {
      await request(app.getHttpServer()).get("/api/v1/topics").expect(200);
      await request(app.getHttpServer()).get("/api/v1/topics").set(bearer(validToken)).expect(200);
    });

    it("still rejects a malformed token on an optional-auth route", async () => {
      await request(app.getHttpServer())
        .get("/api/v1/topics")
        .set("Authorization", "Bearer malformed")
        .expect(401);
    });
  });

  describe("routing and forwarding", () => {
    it.each([
      ["/api/v1/topics", "/content/topics"],
      ["/api/v1/questions/l4-001", "/content/questions/l4-001"],
      ["/api/v1/resources?type=PDF", "/content/resources?type=PDF"],
      ["/api/v1/problems/P002", "/content/problems/P002"],
      ["/api/v1/action-plans/APT-P002-01", "/content/action-plans/APT-P002-01"],
      ["/api/v1/assessments/ass-1", "/assessment/assessments/ass-1"],
    ])("routes %s to the owning service", async (path, expected) => {
      const res = await request(app.getHttpServer()).get(path).expect(200);
      expect(res.body.url).toBe(expected);
    });

    it("preserves method, query string and JSON body", async () => {
      const res = await request(app.getHttpServer())
        .post("/api/v1/topics?alpha=1&beta=two")
        .set(bearer(validToken))
        .send({ title: "Speaking Up", nested: { ok: true } })
        .expect(200);

      const body = res.body as EchoBody;
      expect(body.method).toBe("POST");
      expect(body.url).toBe("/content/topics?alpha=1&beta=two");
      expect(JSON.parse(body.body)).toEqual({ title: "Speaking Up", nested: { ok: true } });
    });

    it("returns 404 for an unknown gateway domain", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/unknown/thing")
        .set(bearer(validToken))
        .expect(404);

      expect(res.body.message).toBe("Unknown API route");
    });

    it("rejects encoded path traversal", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/%2e%2e%2fadministrator")
        .set(bearer(validToken))
        .expect(400);

      expect(res.body.message).toBe("Invalid request path");
    });
  });

  describe("downstream failures", () => {
    it("preserves a downstream 404", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/missing")
        .set(bearer(validToken))
        .expect(404);

      expect(res.body.message).toBe("User not found");
      expect(res.body.error).toBe("Not Found");
    });

    it("preserves a downstream 5xx", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/boom")
        .set(bearer(validToken))
        .expect(500);

      expect(res.body.message).toBe("downstream exploded");
    });

    it("returns 504 when a downstream times out", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/slow")
        .set(bearer(validToken))
        .expect(504);

      expect(res.body.error).toBe("Gateway Timeout");
    });

    it("returns 502 when a downstream is unavailable", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/progress")
        .set(bearer(validToken))
        .expect(502);

      expect(res.body.error).toBe("Bad Gateway");
      expect(JSON.stringify(res.body)).not.toContain(`127.0.0.1:${deadPort}`);
    });
  });

  describe("correlation ids", () => {
    it("accepts and propagates a valid inbound request id", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/topics")
        .set("x-request-id", "client-req-123")
        .expect(200);

      expect(res.headers["x-request-id"]).toBe("client-req-123");
      expect((res.body as EchoBody).headers["x-request-id"]).toBe("client-req-123");
    });

    it("generates a UUID when the inbound id is invalid", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/topics")
        .set("x-request-id", "bad id!")
        .expect(200);

      expect(res.headers["x-request-id"]).toMatch(
        /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
      );
      expect(res.headers["x-request-id"]).not.toBe("bad id!");
    });

    it("includes the correlation id in normalized errors", async () => {
      const res = await request(app.getHttpServer())
        .get("/api/v1/users/me")
        .set("x-request-id", "error-req-123")
        .expect(401);

      expect(res.body.correlationId).toBe("error-req-123");
      expect(res.body.requestId).toBe("error-req-123");
      expect(res.body.timestamp).toEqual(expect.any(String));
    });
  });

  describe("health, CORS and docs", () => {
    it("serves liveness", async () => {
      const res = await request(app.getHttpServer()).get("/health").expect(200);
      expect(res.body).toMatchObject({ status: "ok", service: "conficircle.api-gateway" });
    });

    it("reports readiness and does not expose internal addresses", async () => {
      const res = await request(app.getHttpServer()).get("/health/ready").expect(503);
      expect(res.body.status).toBe("degraded");
      expect(res.body.dependencies.progress.status).toBe("down");
      expect(JSON.stringify(res.body)).not.toContain("http://");
      expect(JSON.stringify(res.body)).not.toContain("127.0.0.1");
    });

    it("allows a configured CORS origin", async () => {
      const res = await request(app.getHttpServer())
        .get("/health")
        .set("Origin", "http://localhost:5173")
        .expect(200);
      expect(res.headers["access-control-allow-origin"]).toBe("http://localhost:5173");
    });

    it("does not allow an unconfigured CORS origin", async () => {
      const res = await request(app.getHttpServer())
        .get("/health")
        .set("Origin", "https://evil.example")
        .expect(200);
      expect(res.headers["access-control-allow-origin"]).toBeUndefined();
    });

    it("serves Swagger UI", async () => {
      const res = await request(app.getHttpServer()).get("/docs").expect(200);
      expect(res.text).toContain("swagger");
    });
  });
});
