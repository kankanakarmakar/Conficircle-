import { Controller, Get, Res } from "@nestjs/common";
import { SkipThrottle } from "@nestjs/throttler";
import { ApiOperation, ApiResponse, ApiTags } from "@nestjs/swagger";
import type { Response } from "express";
import { config, type ServiceName } from "../config/config";

interface DependencyStatus {
  status: "up" | "down";
  latencyMs?: number;
}

const DEPENDENCY_TIMEOUT_MS = 2_000;

@ApiTags("Health")
@Controller("health")
@SkipThrottle()
export class HealthController {
  @Get()
  @ApiOperation({ summary: "Gateway process liveness" })
  @ApiResponse({ status: 200, description: "Gateway process is running" })
  check() {
    return {
      status: "ok",
      service: "conficircle.api-gateway",
      version: "0.1.0",
      timestamp: new Date().toISOString(),
    };
  }

  @Get("ready")
  @ApiOperation({ summary: "Readiness: probes all required downstream services" })
  @ApiResponse({ status: 200, description: "All required dependencies are reachable" })
  @ApiResponse({ status: 503, description: "One or more dependencies are unreachable" })
  async ready(@Res({ passthrough: true }) response: Response) {
    const services = Object.entries(config.serviceUrls) as Array<[ServiceName, string]>;

    const checks = await Promise.all(
      services.map(async ([service, baseUrl]): Promise<[ServiceName, DependencyStatus]> => {
        const startedAt = Date.now();
        const controller = new AbortController();
        const timer = setTimeout(
          () => controller.abort(),
          Math.min(DEPENDENCY_TIMEOUT_MS, config.requestTimeoutMs),
        );

        try {
          const res = await fetch(`${baseUrl}/health`, {
            method: "GET",
            redirect: "manual",
            signal: controller.signal,
          });
          return [
            service,
            {
              status: res.ok ? "up" : "down",
              latencyMs: Date.now() - startedAt,
            },
          ];
        } catch {
          return [service, { status: "down", latencyMs: Date.now() - startedAt }];
        } finally {
          clearTimeout(timer);
        }
      }),
    );

    const dependencies = Object.fromEntries(checks) as Record<ServiceName, DependencyStatus>;
    const healthy = checks.every(([, status]) => status.status === "up");

    response.status(healthy ? 200 : 503);
    return {
      status: healthy ? "ok" : "degraded",
      service: "conficircle.api-gateway",
      dependencies,
      timestamp: new Date().toISOString(),
    };
  }
}
