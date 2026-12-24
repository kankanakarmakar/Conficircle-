import { Controller, Get, Param, Query } from "@nestjs/common";
import {
  ApiBadRequestResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiParam,
  ApiQuery,
  ApiTags,
} from "@nestjs/swagger";
import { WalkthroughService } from "./walkthrough.service";

@ApiTags("walkthrough")
@Controller()
export class WalkthroughController {
  constructor(private readonly walkthrough: WalkthroughService) {}

  @Get("life-areas")
  @ApiOperation({ summary: "List all active life areas" })
  @ApiOkResponse({ description: "List of life areas returned successfully" })
  getLifeAreas() {
    return this.walkthrough.getLifeAreas();
  }

  @Get("life-areas/:lifeAreaId")
  @ApiOperation({ summary: "Get a life area by ID" })
  @ApiParam({ name: "lifeAreaId", description: "Life area identifier" })
  @ApiOkResponse({ description: "Life area returned successfully" })
  @ApiNotFoundResponse({ description: "Life area not found" })
  getLifeArea(@Param("lifeAreaId") lifeAreaId: string) {
    return this.walkthrough.getLifeArea(lifeAreaId);
  }

  @Get("life-areas/:lifeAreaId/need-dimensions")
  @ApiOperation({ summary: "List need dimensions for a life area" })
  @ApiParam({ name: "lifeAreaId", description: "Life area identifier" })
  @ApiOkResponse({ description: "List of need dimensions returned successfully" })
  @ApiNotFoundResponse({ description: "Life area not found" })
  getNeedDimensions(@Param("lifeAreaId") lifeAreaId: string) {
    return this.walkthrough.getNeedDimensions(lifeAreaId);
  }

  @Get("need-dimensions/:needDimensionId")
  @ApiOperation({ summary: "Get a need dimension by ID" })
  @ApiParam({ name: "needDimensionId", description: "Need dimension identifier" })
  @ApiOkResponse({ description: "Need dimension returned successfully" })
  @ApiNotFoundResponse({ description: "Need dimension not found" })
  getNeedDimension(@Param("needDimensionId") needDimensionId: string) {
    return this.walkthrough.getNeedDimension(needDimensionId);
  }

  @Get("need-dimensions/:needDimensionId/problem-areas")
  @ApiOperation({ summary: "List problem areas for a need dimension" })
  @ApiParam({ name: "needDimensionId", description: "Need dimension identifier" })
  @ApiOkResponse({ description: "List of problem areas returned successfully" })
  @ApiNotFoundResponse({ description: "Need dimension not found" })
  getProblemAreas(@Param("needDimensionId") needDimensionId: string) {
    return this.walkthrough.getProblemAreas(needDimensionId);
  }

  @Get("problem-areas/:problemAreaId")
  @ApiOperation({ summary: "Get a problem area by ID" })
  @ApiParam({ name: "problemAreaId", description: "Problem area identifier" })
  @ApiOkResponse({ description: "Problem area returned successfully" })
  @ApiNotFoundResponse({ description: "Problem area not found" })
  getProblemArea(@Param("problemAreaId") problemAreaId: string) {
    return this.walkthrough.getProblemArea(problemAreaId);
  }

  @Get("problem-areas/:problemAreaId/problems")
  @ApiOperation({ summary: "List problems for a problem area" })
  @ApiParam({ name: "problemAreaId", description: "Problem area identifier" })
  @ApiOkResponse({ description: "List of problems returned successfully" })
  @ApiNotFoundResponse({ description: "Problem area not found" })
  getProblems(@Param("problemAreaId") problemAreaId: string) {
    return this.walkthrough.getProblems(problemAreaId);
  }

  @Get("problems/:problemId")
  @ApiOperation({ summary: "Get a problem by ID" })
  @ApiParam({ name: "problemId", description: "Problem identifier" })
  @ApiOkResponse({ description: "Problem returned successfully" })
  @ApiNotFoundResponse({ description: "Problem not found" })
  getProblem(@Param("problemId") problemId: string) {
    return this.walkthrough.getProblem(problemId);
  }

  @Get("problems/:problemId/goals")
  @ApiOperation({ summary: "List goals for a problem" })
  @ApiParam({ name: "problemId", description: "Problem identifier" })
  @ApiOkResponse({ description: "List of goals for the problem returned successfully" })
  @ApiNotFoundResponse({ description: "Problem not found" })
  getGoalsForProblem(@Param("problemId") problemId: string) {
    return this.walkthrough.getGoalsForProblem(problemId);
  }

  @Get("goals/:goalId")
  @ApiOperation({ summary: "Get a goal by ID" })
  @ApiParam({ name: "goalId", description: "Goal identifier" })
  @ApiOkResponse({ description: "Goal returned successfully" })
  @ApiNotFoundResponse({ description: "Goal not found" })
  getGoal(@Param("goalId") goalId: string) {
    return this.walkthrough.getGoal(goalId);
  }

  @Get("problem-goals/:problemGoalId")
  @ApiOperation({ summary: "Get a problem-goal mapping by ID" })
  @ApiParam({ name: "problemGoalId", description: "Problem-goal identifier" })
  @ApiOkResponse({ description: "Problem-goal mapping returned successfully" })
  @ApiNotFoundResponse({ description: "Problem goal not found" })
  getProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getProblemGoal(problemGoalId);
  }

  @Get("problem-goals/:problemGoalId/questions")
  @ApiOperation({ summary: "List scenario questions for a problem-goal" })
  @ApiParam({ name: "problemGoalId", description: "Problem-goal identifier" })
  @ApiOkResponse({ description: "List of scenario questions returned successfully" })
  @ApiNotFoundResponse({ description: "Problem goal not found" })
  getQuestionsForProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getQuestionsForProblemGoal(problemGoalId);
  }

  @Get("questions/:questionId")
  @ApiOperation({ summary: "Get a scenario question by ID" })
  @ApiParam({ name: "questionId", description: "Question identifier" })
  @ApiOkResponse({ description: "Scenario question returned successfully" })
  @ApiNotFoundResponse({ description: "Question not found" })
  getQuestion(@Param("questionId") questionId: string) {
    return this.walkthrough.getQuestion(questionId);
  }

  @Get("resources")
  @ApiOperation({ summary: "List resources, optionally filtered by type" })
  @ApiQuery({
    name: "type",
    required: false,
    enum: ["VIDEO", "TOOL", "THUMBNAIL", "IMAGE"],
    description: "Optional resource type filter",
  })
  @ApiOkResponse({ description: "List of resources returned successfully" })
  @ApiBadRequestResponse({ description: "Unsupported resource type" })
  getResources(@Query("type") type?: string) {
    return this.walkthrough.getResources(type);
  }

  @Get("resources/:resourceId")
  @ApiOperation({ summary: "Get a resource by ID" })
  @ApiParam({ name: "resourceId", description: "Resource identifier" })
  @ApiOkResponse({ description: "Resource returned successfully" })
  @ApiNotFoundResponse({ description: "Resource not found" })
  getResource(@Param("resourceId") resourceId: string) {
    return this.walkthrough.getResource(resourceId);
  }

  @Get("problem-goals/:problemGoalId/resources")
  @ApiOperation({ summary: "List resources linked to a problem-goal" })
  @ApiParam({ name: "problemGoalId", description: "Problem-goal identifier" })
  @ApiOkResponse({ description: "List of resources for the problem-goal returned successfully" })
  @ApiNotFoundResponse({ description: "Problem goal not found" })
  getResourcesForProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getResourcesForProblemGoal(problemGoalId);
  }

  @Get("problem-goals/:problemGoalId/action-plan")
  @ApiOperation({ summary: "Get the action plan for a problem-goal" })
  @ApiParam({ name: "problemGoalId", description: "Problem-goal identifier" })
  @ApiOkResponse({ description: "Action plan returned successfully" })
  @ApiNotFoundResponse({ description: "Problem goal or action plan not found" })
  getActionPlan(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getActionPlan(problemGoalId);
  }

  @Get("action-plans/:actionPlanId")
  @ApiOperation({ summary: "Get an action plan by ID" })
  @ApiParam({ name: "actionPlanId", description: "Action plan identifier" })
  @ApiOkResponse({ description: "Action plan returned successfully" })
  @ApiNotFoundResponse({ description: "Action plan not found" })
  getActionPlanById(@Param("actionPlanId") actionPlanId: string) {
    return this.walkthrough.getActionPlanById(actionPlanId);
  }
}
