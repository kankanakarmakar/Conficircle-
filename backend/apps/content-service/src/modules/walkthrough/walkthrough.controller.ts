import { Controller, Get, Param, Query } from "@nestjs/common";
import { WalkthroughService } from "./walkthrough.service";

@Controller()
export class WalkthroughController {
  constructor(private readonly walkthrough: WalkthroughService) {}

  @Get("life-areas")
  getLifeAreas() {
    return this.walkthrough.getLifeAreas();
  }

  @Get("life-areas/:lifeAreaId")
  getLifeArea(@Param("lifeAreaId") lifeAreaId: string) {
    return this.walkthrough.getLifeArea(lifeAreaId);
  }

  @Get("life-areas/:lifeAreaId/need-dimensions")
  getNeedDimensions(@Param("lifeAreaId") lifeAreaId: string) {
    return this.walkthrough.getNeedDimensions(lifeAreaId);
  }

  @Get("need-dimensions/:needDimensionId")
  getNeedDimension(@Param("needDimensionId") needDimensionId: string) {
    return this.walkthrough.getNeedDimension(needDimensionId);
  }

  @Get("need-dimensions/:needDimensionId/problem-areas")
  getProblemAreas(@Param("needDimensionId") needDimensionId: string) {
    return this.walkthrough.getProblemAreas(needDimensionId);
  }

  @Get("problem-areas/:problemAreaId")
  getProblemArea(@Param("problemAreaId") problemAreaId: string) {
    return this.walkthrough.getProblemArea(problemAreaId);
  }

  @Get("problem-areas/:problemAreaId/problems")
  getProblems(@Param("problemAreaId") problemAreaId: string) {
    return this.walkthrough.getProblems(problemAreaId);
  }

  @Get("problems/:problemId")
  getProblem(@Param("problemId") problemId: string) {
    return this.walkthrough.getProblem(problemId);
  }

  @Get("problems/:problemId/goals")
  getGoalsForProblem(@Param("problemId") problemId: string) {
    return this.walkthrough.getGoalsForProblem(problemId);
  }

  @Get("goals/:goalId")
  getGoal(@Param("goalId") goalId: string) {
    return this.walkthrough.getGoal(goalId);
  }

  @Get("problem-goals/:problemGoalId")
  getProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getProblemGoal(problemGoalId);
  }

  @Get("problem-goals/:problemGoalId/questions")
  getQuestionsForProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getQuestionsForProblemGoal(problemGoalId);
  }

  @Get("questions/:questionId")
  getQuestion(@Param("questionId") questionId: string) {
    return this.walkthrough.getQuestion(questionId);
  }

  @Get("resources")
  getResources(@Query("type") type?: string) {
    return this.walkthrough.getResources(type);
  }

  @Get("resources/:resourceId")
  getResource(@Param("resourceId") resourceId: string) {
    return this.walkthrough.getResource(resourceId);
  }

  @Get("problem-goals/:problemGoalId/resources")
  getResourcesForProblemGoal(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getResourcesForProblemGoal(problemGoalId);
  }

  @Get("problem-goals/:problemGoalId/action-plan")
  getActionPlan(@Param("problemGoalId") problemGoalId: string) {
    return this.walkthrough.getActionPlan(problemGoalId);
  }

  @Get("action-plans/:actionPlanId")
  getActionPlanById(@Param("actionPlanId") actionPlanId: string) {
    return this.walkthrough.getActionPlanById(actionPlanId);
  }
}
