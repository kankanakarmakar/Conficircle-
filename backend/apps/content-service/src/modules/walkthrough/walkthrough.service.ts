import {
  BadRequestException,
  Injectable,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import { config } from "../../config/config";
import {
  activeGoalQuestions,
  activeGoalResources,
  activeLifeAreas,
  activeNeedDimensions,
  activeProblemAreas,
  activeProblemGoals,
  activeProblems,
  activeQuestions,
  activeResources,
  actionPlans,
  goalQuestions,
  goalResources,
  goals,
  lifeAreas,
  needDimensions,
  problemAreas,
  problemGoals,
  problems,
  resources,
  scenarioQuestions,
} from "../../mock-data/walkthrough-data";
import type {
  ActionPlanRecord,
  ApiEnvelope,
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

const RESOURCE_TYPES = new Set(["VIDEO", "TOOL", "THUMBNAIL", "IMAGE"]);

function collection<T>(data: T[]): ApiEnvelope<T[]> {
  return { success: true, data, meta: { total: data.length } };
}

function item<T>(data: T): ApiEnvelope<T> {
  return { success: true, data };
}

@Injectable()
export class WalkthroughService implements OnModuleInit {
  onModuleInit(): void {
    if (config.dataSource !== "mock") {
      throw new Error(
        "DATA_SOURCE=database is not supported by the walkthrough API yet; use DATA_SOURCE=mock.",
      );
    }
    this.validateReferences();
  }

  getLifeAreas(): ApiEnvelope<LifeAreaRecord[]> {
    return collection(activeLifeAreas);
  }

  getLifeArea(id: string): ApiEnvelope<LifeAreaRecord> {
    return item(this.findOrNotFound(activeLifeAreas, id, "Life area"));
  }

  getNeedDimensions(lifeAreaId: string): ApiEnvelope<NeedDimensionRecord[]> {
    this.findOrNotFound(activeLifeAreas, lifeAreaId, "Life area");
    return collection(
      activeNeedDimensions.filter((record) => record.lifeAreaId === lifeAreaId),
    );
  }

  getNeedDimension(id: string): ApiEnvelope<NeedDimensionRecord> {
    return item(this.findOrNotFound(activeNeedDimensions, id, "Need dimension"));
  }

  getProblemAreas(needDimensionId: string): ApiEnvelope<ProblemAreaRecord[]> {
    this.findOrNotFound(activeNeedDimensions, needDimensionId, "Need dimension");
    return collection(
      activeProblemAreas.filter((record) => record.needDimensionId === needDimensionId),
    );
  }

  getProblemArea(id: string): ApiEnvelope<ProblemAreaRecord> {
    return item(this.findOrNotFound(activeProblemAreas, id, "Problem area"));
  }

  getProblems(problemAreaId: string): ApiEnvelope<ProblemRecord[]> {
    this.findOrNotFound(activeProblemAreas, problemAreaId, "Problem area");
    return collection(
      activeProblems.filter((record) => record.problemAreaId === problemAreaId),
    );
  }

  getProblem(id: string): ApiEnvelope<ProblemRecord> {
    return item(this.findOrNotFound(activeProblems, id, "Problem"));
  }

  getGoalsForProblem(problemId: string): ApiEnvelope<Array<GoalRecord & {
    problemGoalId: string;
    goalSlot: number;
    isDefault: boolean;
  }>> {
    this.findOrNotFound(activeProblems, problemId, "Problem");
    const mappings = activeProblemGoals
      .filter((record) => record.problemId === problemId)
      .sort((a, b) => a.goalSlot - b.goalSlot);
    return collection(
      mappings.map((mapping) => ({
        ...this.resolveGoal(mapping.goalId),
        problemGoalId: mapping.id,
        goalSlot: mapping.goalSlot,
        isDefault: mapping.isDefault,
      })),
    );
  }

  getGoal(id: string): ApiEnvelope<GoalRecord> {
    return item(this.findOrNotFound(goals, id, "Goal"));
  }

  getProblemGoal(id: string): ApiEnvelope<ProblemGoalRecord & { goal: GoalRecord }> {
    const mapping = this.findOrNotFound(activeProblemGoals, id, "Problem goal");
    return item({ ...mapping, goal: this.resolveGoal(mapping.goalId) });
  }

  getQuestionsForProblemGoal(
    problemGoalId: string,
  ): ApiEnvelope<PublicQuestionRecord[]> {
    this.findOrNotFound(activeProblemGoals, problemGoalId, "Problem goal");
    const mappings = activeGoalQuestions
      .filter((record) => record.problemGoalId === problemGoalId)
      .sort((a, b) => a.displayOrder - b.displayOrder || a.id.localeCompare(b.id));
    return collection(
      mappings.map((mapping) => this.publicQuestion(mapping.questionId, mapping.displayOrder)),
    );
  }

  getQuestion(id: string): ApiEnvelope<PublicQuestionRecord> {
    return item(this.publicQuestion(id));
  }

  getResources(type?: string): ApiEnvelope<ResourceRecord[]> {
    const normalizedType = type?.trim().toUpperCase();
    if (normalizedType && !RESOURCE_TYPES.has(normalizedType)) {
      throw new BadRequestException(
        `Unsupported resource type "${type}". Expected VIDEO, TOOL, THUMBNAIL, or IMAGE.`,
      );
    }
    return collection(
      activeResources.filter((record) => !normalizedType || record.type === normalizedType),
    );
  }

  getResource(id: string): ApiEnvelope<ResourceRecord> {
    return item(this.findOrNotFound(activeResources, id, "Resource"));
  }

  getResourcesForProblemGoal(
    problemGoalId: string,
  ): ApiEnvelope<Array<ProblemGoalResourceRecord & { resource: ResourceRecord }>> {
    this.findOrNotFound(activeProblemGoals, problemGoalId, "Problem goal");
    const mappings = activeGoalResources
      .filter((record) => record.problemGoalId === problemGoalId)
      .sort((a, b) => a.displayOrder - b.displayOrder || a.id.localeCompare(b.id));
    return collection(
      mappings
        .filter((mapping) => activeResources.some((record) => record.id === mapping.resourceId))
        .map((mapping) => ({
          ...mapping,
          resource: this.resolveResource(mapping.resourceId),
        })),
    );
  }

  getActionPlan(problemGoalId: string): ApiEnvelope<ActionPlanRecord> {
    this.findOrNotFound(activeProblemGoals, problemGoalId, "Problem goal");
    const actionPlan = actionPlans.find((record) => record.problemGoalId === problemGoalId);
    if (!actionPlan) {
      throw new NotFoundException(`Action plan for problem goal ${problemGoalId} not found`);
    }
    return item(actionPlan);
  }

  getActionPlanById(id: string): ApiEnvelope<ActionPlanRecord> {
    return item(this.findOrNotFound(actionPlans, id, "Action plan"));
  }

  private publicQuestion(
    id: string,
    displayOrder?: number,
  ): PublicQuestionRecord {
    const question = this.findOrNotFound(activeQuestions, id, "Question");
    return {
      id: question.id,
      questionText: question.questionText,
      ...(displayOrder === undefined ? {} : { displayOrder }),
      options: question.options.map((option) => ({ ...option })),
    };
  }

  private resolveGoal(id: string): GoalRecord {
    const goal = goals.find((record) => record.id === id);
    if (!goal) throw new Error(`Walkthrough data references missing goal ${id}`);
    return goal;
  }

  private resolveResource(id: string): ResourceRecord {
    const resource = resources.find((record) => record.id === id);
    if (!resource) throw new Error(`Walkthrough data references missing resource ${id}`);
    return resource;
  }

  private findOrNotFound<T extends { id: string }>(
    records: T[],
    id: string,
    label: string,
  ): T {
    const record = records.find((entry) => entry.id === id);
    if (!record) throw new NotFoundException(`${label} ${id} not found`);
    return record;
  }

  private validateReferences(): void {
    const idSet = (records: Array<{ id: string }>) =>
      new Set(records.map((record) => record.id));
    const lifeAreaIds = idSet(lifeAreas);
    const needDimensionIds = idSet(needDimensions);
    const problemAreaIds = idSet(problemAreas);
    const problemIds = idSet(problems);
    const goalIds = idSet(goals);
    const problemGoalIds = idSet(problemGoals);
    const questionIds = idSet(scenarioQuestions);
    const resourceIds = idSet(resources);

    this.ensureReferences(
      needDimensions.map((record) => record.lifeAreaId),
      lifeAreaIds,
      "need dimension → life area",
    );
    this.ensureReferences(
      problemAreas.map((record) => record.needDimensionId),
      needDimensionIds,
      "problem area → need dimension",
    );
    this.ensureReferences(
      problems.map((record) => record.problemAreaId),
      problemAreaIds,
      "problem → problem area",
    );
    this.ensureReferences(problemGoals.map((record) => record.problemId), problemIds, "problem goal → problem");
    this.ensureReferences(problemGoals.map((record) => record.goalId), goalIds, "problem goal → goal");
    this.ensureReferences(
      goalQuestions.map((record) => record.problemGoalId),
      problemGoalIds,
      "question mapping → problem goal",
    );
    this.ensureReferences(
      goalQuestions.map((record) => record.questionId),
      questionIds,
      "question mapping → question",
    );
    this.ensureReferences(
      goalResources.map((record) => record.problemGoalId),
      problemGoalIds,
      "resource mapping → problem goal",
    );
    this.ensureReferences(
      goalResources.map((record) => record.resourceId),
      resourceIds,
      "resource mapping → resource",
    );
    this.ensureReferences(
      actionPlans.map((record) => record.problemGoalId),
      problemGoalIds,
      "action plan → problem goal",
    );

    for (const question of scenarioQuestions) {
      if (!question.options.some((option) => option.key === question.bestOptionKey)) {
        throw new Error(`Question ${question.id} refers to missing best option ${question.bestOptionKey}`);
      }
    }
  }

  private ensureReferences(
    references: string[],
    validIds: Set<string>,
    relation: string,
  ): void {
    for (const reference of references) {
      if (!validIds.has(reference)) {
        throw new Error(`Invalid workbook relation ${relation}: ${reference} was not found`);
      }
    }
  }
}
