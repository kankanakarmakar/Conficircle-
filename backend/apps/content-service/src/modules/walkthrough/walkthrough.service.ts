import {
  BadRequestException,
  Inject,
  Injectable,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import type {
  ActionPlanRecord,
  ApiEnvelope,
  GoalRecord,
  LifeAreaRecord,
  NeedDimensionRecord,
  ProblemAreaRecord,
  ProblemRecord,
  PublicQuestionRecord,
  ResourceRecord,
} from "../../mock-data/walkthrough.types";
import {
  WALKTHROUGH_REPOSITORY,
  type ProblemGoalResourceWithResource,
  type ProblemGoalWithGoal,
  type ProblemGoalWithSlot,
  type WalkthroughRepository,
} from "./walkthrough.repository";

const RESOURCE_TYPES = new Set(["VIDEO", "TOOL", "THUMBNAIL", "IMAGE"]);

function collection<T>(data: T[]): ApiEnvelope<T[]> {
  return { success: true, data, meta: { total: data.length } };
}

function item<T>(data: T): ApiEnvelope<T> {
  return { success: true, data };
}

@Injectable()
export class WalkthroughService implements OnModuleInit {
  constructor(
    @Inject(WALKTHROUGH_REPOSITORY)
    private readonly repo: WalkthroughRepository,
  ) {}

  async onModuleInit(): Promise<void> {
    if (this.repo.initialize) {
      await this.repo.initialize();
    }
  }

  async getLifeAreas(): Promise<ApiEnvelope<LifeAreaRecord[]>> {
    return collection(await this.repo.getLifeAreas());
  }

  async getLifeArea(id: string): Promise<ApiEnvelope<LifeAreaRecord>> {
    return item(this.requireFound(await this.repo.getLifeArea(id), "Life area", id));
  }

  async getNeedDimensions(
    lifeAreaId: string,
  ): Promise<ApiEnvelope<NeedDimensionRecord[]>> {
    this.requireFound(await this.repo.getLifeArea(lifeAreaId), "Life area", lifeAreaId);
    return collection(await this.repo.getNeedDimensions(lifeAreaId));
  }

  async getNeedDimension(id: string): Promise<ApiEnvelope<NeedDimensionRecord>> {
    return item(
      this.requireFound(await this.repo.getNeedDimension(id), "Need dimension", id),
    );
  }

  async getProblemAreas(
    needDimensionId: string,
  ): Promise<ApiEnvelope<ProblemAreaRecord[]>> {
    this.requireFound(
      await this.repo.getNeedDimension(needDimensionId),
      "Need dimension",
      needDimensionId,
    );
    return collection(await this.repo.getProblemAreas(needDimensionId));
  }

  async getProblemArea(id: string): Promise<ApiEnvelope<ProblemAreaRecord>> {
    return item(
      this.requireFound(await this.repo.getProblemArea(id), "Problem area", id),
    );
  }

  async getProblems(problemAreaId: string): Promise<ApiEnvelope<ProblemRecord[]>> {
    this.requireFound(
      await this.repo.getProblemArea(problemAreaId),
      "Problem area",
      problemAreaId,
    );
    return collection(await this.repo.getProblems(problemAreaId));
  }

  async getProblem(id: string): Promise<ApiEnvelope<ProblemRecord>> {
    return item(this.requireFound(await this.repo.getProblem(id), "Problem", id));
  }

  async getGoalsForProblem(
    problemId: string,
  ): Promise<ApiEnvelope<ProblemGoalWithSlot[]>> {
    this.requireFound(await this.repo.getProblem(problemId), "Problem", problemId);
    return collection(await this.repo.getGoalsForProblem(problemId));
  }

  async getGoal(id: string): Promise<ApiEnvelope<GoalRecord>> {
    return item(this.requireFound(await this.repo.getGoal(id), "Goal", id));
  }

  async getProblemGoal(id: string): Promise<ApiEnvelope<ProblemGoalWithGoal>> {
    return item(
      this.requireFound(await this.repo.getProblemGoal(id), "Problem goal", id),
    );
  }

  async getQuestionsForProblemGoal(
    problemGoalId: string,
  ): Promise<ApiEnvelope<PublicQuestionRecord[]>> {
    this.requireFound(
      await this.repo.getProblemGoal(problemGoalId),
      "Problem goal",
      problemGoalId,
    );
    return collection(await this.repo.getQuestionsForProblemGoal(problemGoalId));
  }

  async getQuestion(id: string): Promise<ApiEnvelope<PublicQuestionRecord>> {
    return item(
      this.requireFound(await this.repo.getPublicQuestion(id), "Question", id),
    );
  }

  async getResources(type?: string): Promise<ApiEnvelope<ResourceRecord[]>> {
    const normalizedType = type?.trim().toUpperCase();
    if (normalizedType && !RESOURCE_TYPES.has(normalizedType)) {
      throw new BadRequestException(
        `Unsupported resource type "${type}". Expected VIDEO, TOOL, THUMBNAIL, or IMAGE.`,
      );
    }
    return collection(await this.repo.getResources(normalizedType || undefined));
  }

  async getResource(id: string): Promise<ApiEnvelope<ResourceRecord>> {
    return item(
      this.requireFound(await this.repo.getResource(id), "Resource", id),
    );
  }

  async getResourcesForProblemGoal(
    problemGoalId: string,
  ): Promise<ApiEnvelope<ProblemGoalResourceWithResource[]>> {
    this.requireFound(
      await this.repo.getProblemGoal(problemGoalId),
      "Problem goal",
      problemGoalId,
    );
    return collection(await this.repo.getResourcesForProblemGoal(problemGoalId));
  }

  async getActionPlan(problemGoalId: string): Promise<ApiEnvelope<ActionPlanRecord>> {
    this.requireFound(
      await this.repo.getProblemGoal(problemGoalId),
      "Problem goal",
      problemGoalId,
    );
    const actionPlan = await this.repo.getActionPlanByProblemGoal(problemGoalId);
    if (!actionPlan) {
      throw new NotFoundException(
        `Action plan for problem goal ${problemGoalId} not found`,
      );
    }
    return item(actionPlan);
  }

  async getActionPlanById(id: string): Promise<ApiEnvelope<ActionPlanRecord>> {
    return item(
      this.requireFound(await this.repo.getActionPlanById(id), "Action plan", id),
    );
  }

  private requireFound<T>(record: T | null, label: string, id: string): T {
    if (!record) {
      throw new NotFoundException(`${label} ${id} not found`);
    }
    return record;
  }
}
