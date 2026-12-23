import { loadConfig } from "../src/config/config";
import { RedisThrottlerStorage, parseRedisUrl } from "../src/common/redis-throttler.storage";

describe("Redis rate-limit configuration & storage", () => {
  describe("parseRedisUrl & loadConfig", () => {
    it("parses redis:// and rediss:// URLs with auth and db", () => {
      expect(parseRedisUrl("redis://localhost:16379")).toEqual({
        host: "localhost",
        port: 16379,
        tls: false,
        username: undefined,
        password: undefined,
        db: undefined,
      });

      expect(parseRedisUrl("rediss://default:secret@redis.example.com:6380/2")).toEqual({
        host: "redis.example.com",
        port: 6380,
        tls: true,
        username: "default",
        password: "secret",
        db: 2,
      });
    });

    it("requires REDIS_URL when RATE_LIMIT_STORAGE=redis", () => {
      expect(() =>
        loadConfig({
          NODE_ENV: "test",
          RATE_LIMIT_STORAGE: "redis",
          REDIS_URL: "",
        }),
      ).toThrow(/REDIS_URL is required/);
    });

    it("accepts RATE_LIMIT_STORAGE=redis with valid REDIS_URL", () => {
      const cfg = loadConfig({
        NODE_ENV: "test",
        RATE_LIMIT_STORAGE: "redis",
        REDIS_URL: "redis://127.0.0.1:16379",
        RATE_LIMIT_PREFIX: "custom:rl",
        RATE_LIMIT_FAIL_OPEN: "false",
      });
      expect(cfg.rateLimitStorage).toBe("redis");
      expect(cfg.rateLimitPrefix).toBe("custom:rl");
      expect(cfg.rateLimitFailOpen).toBe(false);
    });
  });

  describe("failure modes when Redis is unreachable", () => {
    it("fails open by default when Redis is unreachable", async () => {
      const storage = new RedisThrottlerStorage({
        redisUrl: "redis://127.0.0.1:1",
        failOpen: true,
        commandTimeoutMs: 300,
      });
      try {
        const res = await storage.increment("k1", 60_000, 5, 0, "default");
        expect(res.isBlocked).toBe(false);
        expect(res.totalHits).toBe(1);
      } finally {
        await storage.close();
      }
    });

    it("throws when failOpen is false and Redis is unreachable", async () => {
      const storage = new RedisThrottlerStorage({
        redisUrl: "redis://127.0.0.1:1",
        failOpen: false,
        commandTimeoutMs: 300,
      });
      try {
        await expect(storage.increment("k1", 60_000, 5, 0, "default")).rejects.toThrow();
      } finally {
        await storage.close();
      }
    });
  });

  const testRedisUrl = process.env.TEST_REDIS_URL;
  const describeLiveRedis = testRedisUrl ? describe : describe.skip;

  describeLiveRedis("live Redis multi-replica shared rate limiting", () => {
    let replicaA: RedisThrottlerStorage;
    let replicaB: RedisThrottlerStorage;
    const prefix = `conficircle:test:${Date.now()}`;

    beforeAll(() => {
      replicaA = new RedisThrottlerStorage({
        redisUrl: testRedisUrl!,
        keyPrefix: prefix,
        failOpen: false,
      });
      replicaB = new RedisThrottlerStorage({
        redisUrl: testRedisUrl!,
        keyPrefix: prefix,
        failOpen: false,
      });
    });

    afterAll(async () => {
      await replicaA.close();
      await replicaB.close();
    });

    it("shares atomic rate-limit counters across two independent replicas", async () => {
      expect(await replicaA.ping()).toBe(true);

      const r1 = await replicaA.increment("user:42:api", 2000, 3, 0, "default");
      expect(r1.totalHits).toBe(1);
      expect(r1.isBlocked).toBe(false);

      const r2 = await replicaB.increment("user:42:api", 2000, 3, 0, "default");
      expect(r2.totalHits).toBe(2);
      expect(r2.isBlocked).toBe(false);

      const r3 = await replicaA.increment("user:42:api", 2000, 3, 0, "default");
      expect(r3.totalHits).toBe(3);
      expect(r3.isBlocked).toBe(false);

      const r4 = await replicaB.increment("user:42:api", 2000, 3, 0, "default");
      expect(r4.totalHits).toBe(4);
      expect(r4.isBlocked).toBe(true);
      expect(r4.timeToBlockExpire).toBeGreaterThanOrEqual(1);
    });

    it("resets the counter after the TTL window expires", async () => {
      const key = "user:expiry:api";
      await replicaA.increment(key, 300, 1, 0, "default");
      const blocked = await replicaB.increment(key, 300, 1, 0, "default");
      expect(blocked.isBlocked).toBe(true);

      await new Promise((r) => setTimeout(r, 400));

      const afterReset = await replicaA.increment(key, 300, 1, 0, "default");
      expect(afterReset.totalHits).toBe(1);
      expect(afterReset.isBlocked).toBe(false);
    });
  });
});
