import { Injectable } from "@nestjs/common";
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
  GoalRecord,
  LifeAreaRecord,
  NeedDimensionRecord,
  ProblemAreaRecord,
  ProblemRecord,
  PublicQuestionRecord,
  ResourceRecord,
} from "../../mock-data/walkthrough.types";
import type {
  ProblemGoalResourceWithResource,
  ProblemGoalWithGoal,
  ProblemGoalWithSlot,
  WalkthroughRepository,
} from "./walkthrough.repository";

@Injectable()
export class MockWalkthroughRepository implements WalkthroughRepository {
  initialize(): void {
    this.validateReferences();
  }

  async getLifeAreas(): Promise<LifeAreaRecord[]> {
    return activeLifeAreas;
  }

  async getLifeArea(id: string): Promise<LifeAreaRecord | null> {
    return activeLifeAreas.find((record) => record.id === id) ?? null;
  }

  async getNeedDimensions(lifeAreaId: string): Promise<NeedDimensionRecord[]> {
    return activeNeedDimensions.filter((record) => record.lifeAreaId === lifeAreaId);
  }

  async getNeedDimension(id: string): Promise<NeedDimensionRecord | null> {
    return activeNeedDimensions.find((record) => record.id === id) ?? null;
  }

  async getProblemAreas(needDimensionId: string): Promise<ProblemAreaRecord[]> {
    return activeProblemAreas.filter(
      (record) => record.needDimensionId === needDimensionId,
    );
  }

  async getProblemArea(id: string): Promise<ProblemAreaRecord | null> {
    return activeProblemAreas.find((record) => record.id === id) ?? null;
  }

  async getProblems(problemAreaId: string): Promise<ProblemRecord[]> {
    return activeProblems.filter((record) => record.problemAreaId === problemAreaId);
  }

  async getProblem(id: string): Promise<ProblemRecord | null> {
    return activeProblems.find((record) => record.id === id) ?? null;
  }

  async getGoalsForProblem(problemId: string): Promise<ProblemGoalWithSlot[]> {
    const mappings = activeProblemGoals
      .filter((record) => record.problemId === problemId)
      .sort((a, b) => a.goalSlot - b.goalSlot);
    return mappings.map((mapping) => ({
      ...this.resolveGoal(mapping.goalId),
      problemGoalId: mapping.id,
      goalSlot: mapping.goalSlot,
      isDefault: mapping.isDefault,
    }));
  }

  async getGoal(id: string): Promise<GoalRecord | null> {
    return goals.find((record) => record.id === id) ?? null;
  }

  async getProblemGoal(id: string): Promise<ProblemGoalWithGoal | null> {
    const mapping = activeProblemGoals.find((record) => record.id === id);
    if (!mapping) return null;
    return { ...mapping, goal: this.resolveGoal(mapping.goalId) };
  }

  async getQuestionsForProblemGoal(
    problemGoalId: string,
  ): Promise<PublicQuestionRecord[]> {
    const mappings = activeGoalQuestions
      .filter((record) => record.problemGoalId === problemGoalId)
      .sort((a, b) => a.displayOrder - b.displayOrder || a.id.localeCompare(b.id));
    return mappings.map((mapping) => {
      const q = this.resolveActiveQuestion(mapping.questionId);
      return {
        id: q.id,
        questionText: q.questionText,
        displayOrder: mapping.displayOrder,
        options: q.options.map((option) => ({ ...option })),
      };
    });
  }

  async getPublicQuestion(id: string): Promise<PublicQuestionRecord | null> {
    const question = activeQuestions.find((record) => record.id === id);
    if (!question) return null;
    return {
      id: question.id,
      questionText: question.questionText,
      options: question.options.map((option) => ({ ...option })),
    };
  }

  async getResources(type?: string): Promise<ResourceRecord[]> {
    return activeResources.filter((record) => !type || record.type === type);
  }

  async getResource(id: string): Promise<ResourceRecord | null> {
    return activeResources.find((record) => record.id === id) ?? null;
  }

  async getResourcesForProblemGoal(
    problemGoalId: string,
  ): Promise<ProblemGoalResourceWithResource[]> {
    const mappings = activeGoalResources
      .filter((record) => record.problemGoalId === problemGoalId)
      .sort((a, b) => a.displayOrder - b.displayOrder || a.id.localeCompare(b.id));
    return mappings
      .filter((mapping) =>
        activeResources.some((record) => record.id === mapping.resourceId),
      )
      .map((mapping) => ({
        ...mapping,
        resource: this.resolveResource(mapping.resourceId),
      }));
  }

  async getActionPlanByProblemGoal(
    problemGoalId: string,
  ): Promise<ActionPlanRecord | null> {
    return (
      actionPlans.find((record) => record.problemGoalId === problemGoalId) ?? null
    );
  }

  async getActionPlanById(id: string): Promise<ActionPlanRecord | null> {
    return actionPlans.find((record) => record.id === id) ?? null;
  }

  private resolveGoal(id: string): GoalRecord {
    const goal = goals.find((record) => record.id === id);
    if (!goal) throw new Error(`Walkthrough data references missing goal ${id}`);
    return goal;
  }

  private resolveResource(id: string): ResourceRecord {
    const resource = resources.find((record) => record.id === id);
    if (!resource) {
      throw new Error(`Walkthrough data references missing resource ${id}`);
    }
    return resource;
  }

  private resolveActiveQuestion(id: string) {
    const question = activeQuestions.find((record) => record.id === id);
    if (!question) {
      throw new Error(`Walkthrough data references missing question ${id}`);
    }
    return question;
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
    this.ensureReferences(
      problemGoals.map((record) => record.problemId),
      problemIds,
      "problem goal → problem",
    );
    this.ensureReferences(
      problemGoals.map((record) => record.goalId),
      goalIds,
      "problem goal → goal",
    );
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
      if (
        !question.options.some((option) => option.key === question.bestOptionKey)
      ) {
        throw new Error(
          `Question ${question.id} refers to missing best option ${question.bestOptionKey}`,
        );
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
        throw new Error(
          `Invalid workbook relation ${relation}: ${reference} was not found`,
        );
      }
    }
  }
}
