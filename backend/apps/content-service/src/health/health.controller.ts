import { Controller, Get } from "@nestjs/common";
import { ApiOkResponse, ApiOperation, ApiTags } from "@nestjs/swagger";

@ApiTags("health")
@Controller("health")
export class HealthController {
  @Get()
  @ApiOperation({ summary: "Check Content Service health status" })
  @ApiOkResponse({ description: "Service is healthy" })
  check() {
    // Low-risk static info: identity comes from config, never from requests.
    return {
      status: "ok",
      service: "conficircle.content-service",
      version: "0.1.0",
      timestamp: new Date().toISOString(),
    };
  }
}
