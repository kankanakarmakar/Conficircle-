import type {
  ActionPlanRecord,
  GoalRecord,
  LifeAreaRecord,
  NeedDimensionRecord,
  ProblemAreaRecord,
  ProblemGoalRecord,
  ProblemGoalResourceRecord,
  ProblemRecord,
  PublicQuestionRecord,
  ResourceRecord,
} from "../../mock-data/walkthrough.types";

export const WALKTHROUGH_REPOSITORY = Symbol("WALKTHROUGH_REPOSITORY");

export interface ProblemGoalWithSlot extends GoalRecord {
  problemGoalId: string;
  goalSlot: number;
  isDefault: boolean;
}

export interface ProblemGoalWithGoal extends ProblemGoalRecord {
  goal: GoalRecord;
}

export interface ProblemGoalResourceWithResource extends ProblemGoalResourceRecord {
  resource: ResourceRecord;
}

export interface WalkthroughRepository {
  initialize?(): Promise<void> | void;
  getLifeAreas(): Promise<LifeAreaRecord[]>;
  getLifeArea(id: string): Promise<LifeAreaRecord | null>;
  getNeedDimensions(lifeAreaId: string): Promise<NeedDimensionRecord[]>;
  getNeedDimension(id: string): Promise<NeedDimensionRecord | null>;
  getProblemAreas(needDimensionId: string): Promise<ProblemAreaRecord[]>;
  getProblemArea(id: string): Promise<ProblemAreaRecord | null>;
  getProblems(problemAreaId: string): Promise<ProblemRecord[]>;
  getProblem(id: string): Promise<ProblemRecord | null>;
  getGoalsForProblem(problemId: string): Promise<ProblemGoalWithSlot[]>;
  getGoal(id: string): Promise<GoalRecord | null>;
  getProblemGoal(id: string): Promise<ProblemGoalWithGoal | null>;
  getQuestionsForProblemGoal(problemGoalId: string): Promise<PublicQuestionRecord[]>;
  getPublicQuestion(id: string): Promise<PublicQuestionRecord | null>;
  getResources(type?: string): Promise<ResourceRecord[]>;
  getResource(id: string): Promise<ResourceRecord | null>;
  getResourcesForProblemGoal(problemGoalId: string): Promise<ProblemGoalResourceWithResource[]>;
  getActionPlanByProblemGoal(problemGoalId: string): Promise<ActionPlanRecord | null>;
  getActionPlanById(id: string): Promise<ActionPlanRecord | null>;
}
