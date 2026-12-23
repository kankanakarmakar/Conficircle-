import { Logger, OnApplicationShutdown } from "@nestjs/common";
import type { ThrottlerStorage } from "@nestjs/throttler";
import type { ThrottlerStorageRecord } from "@nestjs/throttler/dist/throttler-storage-record.interface";
import net from "net";
import tls from "tls";

export interface RedisThrottlerOptions {
  redisUrl: string;
  keyPrefix?: string;
  failOpen?: boolean;
  commandTimeoutMs?: number;
}

interface ParsedRedisUrl {
  host: string;
  port: number;
  tls: boolean;
  username?: string;
  password?: string;
  db?: number;
}

interface PendingCommand {
  resolve: (value: RespValue) => void;
  reject: (err: Error) => void;
  timer: NodeJS.Timeout;
}

type RespValue = string | number | null | RespValue[];

const RATE_LIMIT_LUA = `
local hitKey = KEYS[1]
local blockKey = KEYS[2]
local ttlMs = tonumber(ARGV[1])
local limit = tonumber(ARGV[2])
local blockMs = tonumber(ARGV[3])

local blockPttl = redis.call('PTTL', blockKey)
if blockPttl > 0 then
  local hits = tonumber(redis.call('GET', hitKey) or tostring(limit + 1))
  local hitPttl = redis.call('PTTL', hitKey)
  if hitPttl < 0 then hitPttl = blockPttl end
  return { hits, hitPttl, 1, blockPttl }
end

local hits = redis.call('INCR', hitKey)
local hitPttl = redis.call('PTTL', hitKey)
if hits == 1 or hitPttl < 0 then
  redis.call('PEXPIRE', hitKey, ttlMs)
  hitPttl = ttlMs
end

if hits > limit then
  local effectiveBlock = blockMs > 0 and blockMs or hitPttl
  if effectiveBlock > 0 then
    redis.call('PSETEX', blockKey, effectiveBlock, '1')
  end
  return { hits, hitPttl, 1, effectiveBlock }
end

return { hits, hitPttl, 0, 0 }
`;

export function parseRedisUrl(rawUrl: string): ParsedRedisUrl {
  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    throw new Error("REDIS_URL must be a valid redis:// or rediss:// URL");
  }
  if (parsed.protocol !== "redis:" && parsed.protocol !== "rediss:") {
    throw new Error("REDIS_URL must use redis:// or rediss:// protocol");
  }
  const dbPath = parsed.pathname.replace(/^\//, "");
  let db: number | undefined;
  if (dbPath.length > 0) {
    const num = Number(dbPath);
    if (!Number.isInteger(num) || num < 0) {
      throw new Error("REDIS_URL database index must be a non-negative integer");
    }
    db = num;
  }
  return {
    host: parsed.hostname || "127.0.0.1",
    port: parsed.port ? Number(parsed.port) : 6379,
    tls: parsed.protocol === "rediss:",
    username: parsed.username ? decodeURIComponent(parsed.username) : undefined,
    password: parsed.password ? decodeURIComponent(parsed.password) : undefined,
    db,
  };
}

function encodeRespCommand(args: string[]): Buffer {
  const parts: Buffer[] = [Buffer.from(`*${args.length}\r\n`, "utf8")];
  for (const arg of args) {
    const buf = Buffer.from(arg, "utf8");
    parts.push(Buffer.from(`$${buf.length}\r\n`, "utf8"), buf, Buffer.from("\r\n", "utf8"));
  }
  return Buffer.concat(parts);
}

interface ParseResult {
  value: RespValue;
  isError?: boolean;
  bytesRead: number;
}

function findCrlf(buf: Buffer, offset: number): number {
  for (let i = offset; i < buf.length - 1; i++) {
    if (buf[i] === 13 && buf[i + 1] === 10) return i;
  }
  return -1;
}

function tryParseResp(buf: Buffer, offset = 0): ParseResult | null {
  if (offset >= buf.length) return null;
  const prefix = buf[offset];
  const lineEnd = findCrlf(buf, offset + 1);
  if (lineEnd === -1) return null;

  const line = buf.subarray(offset + 1, lineEnd).toString("utf8");
  const next = lineEnd + 2;

  if (prefix === 43) {
    // '+' Simple String
    return { value: line, bytesRead: next - offset };
  }
  if (prefix === 45) {
    // '-' Error
    return { value: line, isError: true, bytesRead: next - offset };
  }
  if (prefix === 58) {
    // ':' Integer
    return { value: Number(line), bytesRead: next - offset };
  }
  if (prefix === 36) {
    // '$' Bulk String
    const len = Number(line);
    if (len === -1) return { value: null, bytesRead: next - offset };
    if (buf.length < next + len + 2) return null;
    const str = buf.subarray(next, next + len).toString("utf8");
    return { value: str, bytesRead: next + len + 2 - offset };
  }
  if (prefix === 42) {
    // '*' Array
    const count = Number(line);
    if (count === -1) return { value: null, bytesRead: next - offset };
    const items: RespValue[] = [];
    let cursor = next;
    for (let i = 0; i < count; i++) {
      const item = tryParseResp(buf, cursor);
      if (!item) return null;
      if (item.isError) return item;
      items.push(item.value);
      cursor += item.bytesRead;
    }
    return { value: items, bytesRead: cursor - offset };
  }

  throw new Error(`Unsupported Redis RESP prefix byte: ${prefix}`);
}

/**
 * Minimal, zero-dependency Redis ThrottlerStorage using an atomic Lua script.
 * Safe for multi-replica API Gateway deployments (Railway, Docker, Kubernetes).
 */
export class RedisThrottlerStorage
  implements ThrottlerStorage, OnApplicationShutdown
{
  private readonly logger = new Logger(RedisThrottlerStorage.name);
  private readonly parsed: ParsedRedisUrl;
  private readonly keyPrefix: string;
  private readonly failOpen: boolean;
  private readonly commandTimeoutMs: number;

  private socket: net.Socket | tls.TLSSocket | null = null;
  private connectPromise: Promise<void> | null = null;
  private buffer: Buffer = Buffer.alloc(0);
  private queue: PendingCommand[] = [];
  private closed = false;

  constructor(options: RedisThrottlerOptions) {
    this.parsed = parseRedisUrl(options.redisUrl);
    this.keyPrefix = (options.keyPrefix ?? "conficircle:rl").replace(/:+$/, "");
    this.failOpen = options.failOpen ?? true;
    this.commandTimeoutMs = options.commandTimeoutMs ?? 2_000;
  }

  async increment(
    key: string,
    ttl: number,
    limit: number,
    blockDuration: number,
    throttlerName: string,
  ): Promise<ThrottlerStorageRecord> {
    const baseKey = `${this.keyPrefix}:${throttlerName}:${key}`;
    const hitKey = `${baseKey}:hits`;
    const blockKey = `${baseKey}:block`;

    try {
      const raw = await this.sendCommand([
        "EVAL",
        RATE_LIMIT_LUA,
        "2",
        hitKey,
        blockKey,
        String(Math.max(1, Math.floor(ttl))),
        String(Math.max(1, Math.floor(limit))),
        String(Math.max(0, Math.floor(blockDuration))),
      ]);

      if (!Array.isArray(raw) || raw.length < 4) {
        throw new Error("Unexpected Redis rate-limit Lua response");
      }

      const totalHits = Number(raw[0]);
      const hitPttlMs = Math.max(0, Number(raw[1]));
      const isBlocked = Number(raw[2]) === 1;
      const blockPttlMs = Math.max(0, Number(raw[3]));

      return {
        totalHits,
        timeToExpire: Math.ceil(hitPttlMs / 1000),
        isBlocked,
        timeToBlockExpire: isBlocked ? Math.ceil(blockPttlMs / 1000) : 0,
      };
    } catch (err) {
      if (this.failOpen) {
        this.logger.warn(
          `Redis rate-limit error (failing open): ${err instanceof Error ? err.message : String(err)}`,
        );
        return {
          totalHits: 1,
          timeToExpire: Math.ceil(ttl / 1000),
          isBlocked: false,
          timeToBlockExpire: 0,
        };
      }
      throw err;
    }
  }

  async ping(): Promise<boolean> {
    const res = await this.sendCommand(["PING"]);
    return res === "PONG";
  }

  async close(): Promise<void> {
    this.closed = true;
    this.failPending(new Error("RedisThrottlerStorage closed"));
    if (this.socket) {
      this.socket.destroy();
      this.socket = null;
    }
    this.connectPromise = null;
  }

  async onApplicationShutdown(): Promise<void> {
    await this.close();
  }

  private async ensureConnected(): Promise<void> {
    if (this.closed) {
      throw new Error("RedisThrottlerStorage is closed");
    }
    if (this.socket && !this.socket.destroyed && this.socket.writable) {
      return;
    }
    if (this.connectPromise) {
      return this.connectPromise;
    }

    this.connectPromise = this.openConnection().finally(() => {
      this.connectPromise = null;
    });
    return this.connectPromise;
  }

  private async openConnection(): Promise<void> {
    this.buffer = Buffer.alloc(0);

    const socket = await new Promise<net.Socket | tls.TLSSocket>((resolve, reject) => {
      const onError = (err: Error) => {
        clearTimeout(timer);
        reject(err);
      };
      const timer = setTimeout(() => {
        s.destroy();
        reject(new Error(`Redis connection timed out (${this.parsed.host}:${this.parsed.port})`));
      }, this.commandTimeoutMs);

      const s = this.parsed.tls
        ? tls.connect({
            host: this.parsed.host,
            port: this.parsed.port,
            servername: this.parsed.host,
          })
        : net.createConnection({
            host: this.parsed.host,
            port: this.parsed.port,
          });

      s.once("error", onError);
      s.once(this.parsed.tls ? "secureConnect" : "connect", () => {
        clearTimeout(timer);
        s.off("error", onError);
        s.setKeepAlive(true, 15_000);
        s.setNoDelay(true);
        resolve(s);
      });
    });

    this.socket = socket;
    socket.on("data", (chunk: Buffer) => this.handleData(chunk));
    socket.on("error", (err: Error) => {
      this.logger.warn(`Redis socket error: ${err.message}`);
      this.failPending(err);
      socket.destroy();
      if (this.socket === socket) this.socket = null;
    });
    socket.on("close", () => {
      this.failPending(new Error("Redis connection closed"));
      if (this.socket === socket) this.socket = null;
    });

    if (this.parsed.password) {
      const authArgs = this.parsed.username
        ? ["AUTH", this.parsed.username, this.parsed.password]
        : ["AUTH", this.parsed.password];
      await this.writeRaw(authArgs);
    }
    if (this.parsed.db !== undefined && this.parsed.db !== 0) {
      await this.writeRaw(["SELECT", String(this.parsed.db)]);
    }
  }

  private async sendCommand(args: string[]): Promise<RespValue> {
    await this.ensureConnected();
    return this.writeRaw(args);
  }

  private writeRaw(args: string[]): Promise<RespValue> {
    const socket = this.socket;
    if (!socket || socket.destroyed || !socket.writable) {
      return Promise.reject(new Error("Redis socket is not writable"));
    }

    return new Promise<RespValue>((resolve, reject) => {
      const pending: PendingCommand = {
        resolve,
        reject,
        timer: setTimeout(() => {
          const idx = this.queue.indexOf(pending);
          if (idx !== -1) this.queue.splice(idx, 1);
          reject(new Error("Redis command timed out"));
        }, this.commandTimeoutMs),
      };
      this.queue.push(pending);
      socket.write(encodeRespCommand(args));
    });
  }

  private handleData(chunk: Buffer): void {
    this.buffer = Buffer.concat([this.buffer, chunk]);
    while (this.buffer.length > 0) {
      let parsed: ParseResult | null;
      try {
        parsed = tryParseResp(this.buffer, 0);
      } catch (err) {
        this.buffer = Buffer.alloc(0);
        this.failPending(err instanceof Error ? err : new Error(String(err)));
        return;
      }
      if (!parsed) break;
      this.buffer = this.buffer.subarray(parsed.bytesRead);

      const pending = this.queue.shift();
      if (!pending) continue;
      clearTimeout(pending.timer);
      if (parsed.isError) {
        pending.reject(new Error(String(parsed.value)));
      } else {
        pending.resolve(parsed.value);
      }
    }
  }

  private failPending(err: Error): void {
    while (this.queue.length > 0) {
      const pending = this.queue.shift()!;
      clearTimeout(pending.timer);
      pending.reject(err);
    }
  }
}
