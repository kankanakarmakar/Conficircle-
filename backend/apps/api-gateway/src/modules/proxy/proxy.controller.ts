import {
  All,
  Controller,
  Param,
  Req,
  Res,
} from "@nestjs/common";
import type { Response } from "express";
import {
  ApiBearerAuth,
  ApiOperation,
  ApiParam,
  ApiResponse,
  ApiTags,
} from "@nestjs/swagger";
import { ProxyService } from "./proxy.service";
import type { GatewayRequest } from "../../common/jwt-auth.guard";

/**
 * Versioned public surface. Every `/api/v1/<domain>/**` request is routed
 * to exactly one configured downstream service; the gateway contains no
 * domain business logic and no database access.
 */
@ApiTags("Gateway")
@ApiBearerAuth("bearer")
@Controller("api/v1")
export class ProxyController {
  constructor(private readonly proxyService: ProxyService) {}

  @All([":domain", ":domain/*"])
  @ApiOperation({
    summary: "Proxy a versioned API request to its owning microservice",
    description:
      "Domains: auth/users/guest → identity, topics/questions/resources/quicktips → content, " +
      "assessments → assessment, progress/dashboard → progress. Method, query, body and " +
      "status are preserved. Correlation and verified identity headers are injected.",
  })
  @ApiParam({ name: "domain", example: "topics" })
  @ApiResponse({ status: 200, description: "Downstream response relayed" })
  @ApiResponse({ status: 401, description: "Missing, invalid or expired access token" })
  @ApiResponse({ status: 404, description: "Unknown gateway route" })
  @ApiResponse({ status: 429, description: "Rate limit exceeded" })
  @ApiResponse({ status: 502, description: "Downstream service unavailable" })
  @ApiResponse({ status: 504, description: "Downstream service timed out" })
  async relay(
    @Req() request: GatewayRequest,
    @Res() response: Response,
    @Param("domain") domain: string,
  ): Promise<void> {
    const result = await this.proxyService.forward(request, domain);

    for (const [name, value] of Object.entries(result.headers)) {
      response.setHeader(name, value);
    }

    response.status(result.status);
    if (result.body.length > 0) {
      response.send(result.body);
    } else {
      response.end();
    }
  }
}
