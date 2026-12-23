import { Injectable, Logger, ServiceUnavailableException } from "@nestjs/common";
import { PrismaService } from "../../prisma/prisma.service";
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

const RESOURCE_INCLUDE = {
  resourceType: true,
  tool: true,
  video: {
    include: {
      thumbnailResource: true,
    },
  },
} as const;

@Injectable()
export class PrismaWalkthroughRepository implements WalkthroughRepository {
  private readonly logger = new Logger(PrismaWalkthroughRepository.name);

  constructor(private readonly prisma: PrismaService) {}

  private async runQuery<T>(operation: string, fn: () => Promise<T>): Promise<T> {
    try {
      return await fn();
    } catch (err) {
      this.logger.error(`Database query failed (${operation}): ${String(err)}`);
      throw new ServiceUnavailableException(
        `Content database unavailable while executing ${operation}`,
      );
    }
  }

  async getLifeAreas(): Promise<LifeAreaRecord[]> {
    return this.runQuery("getLifeAreas", async () => {
      const rows = await this.prisma.level1LifeArea.findMany({
        where: { isActive: true },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      }));
    });
  }

  async getLifeArea(id: string): Promise<LifeAreaRecord | null> {
    return this.runQuery("getLifeArea", async () => {
      const r = await this.prisma.level1LifeArea.findFirst({
        where: { externalCode: id, isActive: true },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      };
    });
  }

  async getNeedDimensions(lifeAreaId: string): Promise<NeedDimensionRecord[]> {
    return this.runQuery("getNeedDimensions", async () => {
      const rows = await this.prisma.level2NeedDimension.findMany({
        where: { isActive: true, lifeArea: { externalCode: lifeAreaId } },
        include: { lifeArea: { select: { externalCode: true } } },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.externalCode,
        lifeAreaId: r.lifeArea.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      }));
    });
  }

  async getNeedDimension(id: string): Promise<NeedDimensionRecord | null> {
    return this.runQuery("getNeedDimension", async () => {
      const r = await this.prisma.level2NeedDimension.findFirst({
        where: { externalCode: id, isActive: true },
        include: { lifeArea: { select: { externalCode: true } } },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        lifeAreaId: r.lifeArea.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      };
    });
  }

  async getProblemAreas(needDimensionId: string): Promise<ProblemAreaRecord[]> {
    return this.runQuery("getProblemAreas", async () => {
      const rows = await this.prisma.level3ProblemArea.findMany({
        where: {
          isActive: true,
          needDimension: { externalCode: needDimensionId },
        },
        include: { needDimension: { select: { externalCode: true } } },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.externalCode,
        needDimensionId: r.needDimension.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      }));
    });
  }

  async getProblemArea(id: string): Promise<ProblemAreaRecord | null> {
    return this.runQuery("getProblemArea", async () => {
      const r = await this.prisma.level3ProblemArea.findFirst({
        where: { externalCode: id, isActive: true },
        include: { needDimension: { select: { externalCode: true } } },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        needDimensionId: r.needDimension.externalCode,
        name: r.name,
        description: r.description,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      };
    });
  }

  async getProblems(problemAreaId: string): Promise<ProblemRecord[]> {
    return this.runQuery("getProblems", async () => {
      const rows = await this.prisma.level4Problem.findMany({
        where: {
          isActive: true,
          problemArea: { externalCode: problemAreaId },
        },
        include: { problemArea: { select: { externalCode: true } } },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.externalCode,
        problemAreaId: r.problemArea.externalCode,
        title: r.title,
        problemStatement: r.problemStatement,
        introduction: r.introduction,
        keyTakeaway: r.keyTakeaway,
        illustrationResourceCode: r.illustrationResourceCode,
        goalSelectionRequired: r.goalSelectionRequired,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      }));
    });
  }

  async getProblem(id: string): Promise<ProblemRecord | null> {
    return this.runQuery("getProblem", async () => {
      const r = await this.prisma.level4Problem.findFirst({
        where: { externalCode: id, isActive: true },
        include: { problemArea: { select: { externalCode: true } } },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        problemAreaId: r.problemArea.externalCode,
        title: r.title,
        problemStatement: r.problemStatement,
        introduction: r.introduction,
        keyTakeaway: r.keyTakeaway,
        illustrationResourceCode: r.illustrationResourceCode,
        goalSelectionRequired: r.goalSelectionRequired,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
      };
    });
  }

  async getGoalsForProblem(problemId: string): Promise<ProblemGoalWithSlot[]> {
    return this.runQuery("getGoalsForProblem", async () => {
      const rows = await this.prisma.level4ProblemGoal.findMany({
        where: { isActive: true, problem: { externalCode: problemId } },
        include: {
          goal: true,
          problem: { include: { problemArea: { select: { externalCode: true } } } },
        },
        orderBy: [{ goalSlot: "asc" }],
      });
      return rows.map((r) => ({
        id: r.goal.externalCode,
        goalStatement: r.goal.goalStatement,
        goalFocus: r.goal.goalFocus,
        sourceLevel3Code: r.problem.problemArea.externalCode,
        problemGoalId: r.externalCode,
        goalSlot: r.goalSlot,
        isDefault: r.isDefault,
      }));
    });
  }

  async getGoal(id: string): Promise<GoalRecord | null> {
    return this.runQuery("getGoal", async () => {
      const r = await this.prisma.goal.findUnique({
        where: { externalCode: id },
        include: {
          problemGoals: {
            take: 1,
            include: {
              problem: { include: { problemArea: { select: { externalCode: true } } } },
            },
          },
        },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        goalStatement: r.goalStatement,
        goalFocus: r.goalFocus,
        sourceLevel3Code: r.problemGoals[0]?.problem.problemArea.externalCode ?? "",
      };
    });
  }

  async getProblemGoal(id: string): Promise<ProblemGoalWithGoal | null> {
    return this.runQuery("getProblemGoal", async () => {
      const r = await this.prisma.level4ProblemGoal.findFirst({
        where: { externalCode: id, isActive: true },
        include: {
          goal: true,
          problem: {
            select: {
              externalCode: true,
              problemArea: { select: { externalCode: true } },
            },
          },
        },
      });
      if (!r) return null;
      return {
        id: r.externalCode,
        problemId: r.problem.externalCode,
        goalId: r.goal.externalCode,
        goalSlot: r.goalSlot,
        isDefault: r.isDefault,
        isActive: r.isActive,
        goal: {
          id: r.goal.externalCode,
          goalStatement: r.goal.goalStatement,
          goalFocus: r.goal.goalFocus,
          sourceLevel3Code: r.problem.problemArea.externalCode,
        },
      };
    });
  }

  async getQuestionsForProblemGoal(
    problemGoalId: string,
  ): Promise<PublicQuestionRecord[]> {
    return this.runQuery("getQuestionsForProblemGoal", async () => {
      const rows = await this.prisma.level4GoalQuestion.findMany({
        where: {
          isActive: true,
          problemGoal: { externalCode: problemGoalId },
          question: { isActive: true },
        },
        include: {
          question: {
            include: {
              options: { orderBy: [{ optionKey: "asc" }] },
            },
          },
        },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.question.externalCode,
        questionText: r.question.questionText,
        displayOrder: r.displayOrder,
        options: r.question.options.map((opt) => ({
          id: `${r.question.externalCode}:${opt.optionKey}`,
          key: opt.optionKey,
          text: opt.optionText,
        })),
      }));
    });
  }

  async getPublicQuestion(id: string): Promise<PublicQuestionRecord | null> {
    return this.runQuery("getPublicQuestion", async () => {
      const q = await this.prisma.scenarioQuestion.findFirst({
        where: { externalCode: id, isActive: true },
        include: { options: { orderBy: [{ optionKey: "asc" }] } },
      });
      if (!q) return null;
      return {
        id: q.externalCode,
        questionText: q.questionText,
        options: q.options.map((opt) => ({
          id: `${q.externalCode}:${opt.optionKey}`,
          key: opt.optionKey,
          text: opt.optionText,
        })),
      };
    });
  }

  async getResources(type?: string): Promise<ResourceRecord[]> {
    return this.runQuery("getResources", async () => {
      const rows = await this.prisma.resource.findMany({
        where: {
          status: 1,
          ...(type ? { resourceType: { code: type } } : {}),
        },
        include: RESOURCE_INCLUDE,
        orderBy: [{ externalCode: "asc" }],
      });
      return rows.map((r) => this.mapResource(r));
    });
  }

  async getResource(id: string): Promise<ResourceRecord | null> {
    return this.runQuery("getResource", async () => {
      const r = await this.prisma.resource.findFirst({
        where: { externalCode: id, status: 1 },
        include: RESOURCE_INCLUDE,
      });
      if (!r) return null;
      return this.mapResource(r);
    });
  }

  async getResourcesForProblemGoal(
    problemGoalId: string,
  ): Promise<ProblemGoalResourceWithResource[]> {
    return this.runQuery("getResourcesForProblemGoal", async () => {
      const rows = await this.prisma.level4GoalResource.findMany({
        where: {
          isActive: true,
          problemGoal: { externalCode: problemGoalId },
          resource: { status: 1 },
        },
        include: {
          problemGoal: { select: { externalCode: true } },
          resource: { include: RESOURCE_INCLUDE },
        },
        orderBy: [{ displayOrder: "asc" }, { externalCode: "asc" }],
      });
      return rows.map((r) => ({
        id: r.externalCode ?? r.id,
        problemGoalId: r.problemGoal.externalCode,
        resourceId: r.resource.externalCode ?? r.resource.id,
        displayOrder: r.displayOrder,
        isActive: r.isActive,
        resource: this.mapResource(r.resource),
      }));
    });
  }

  async getActionPlanByProblemGoal(
    problemGoalId: string,
  ): Promise<ActionPlanRecord | null> {
    return this.runQuery("getActionPlanByProblemGoal", async () => {
      const r = await this.prisma.actionPlanTemplate.findFirst({
        where: { problemGoal: { externalCode: problemGoalId } },
        include: {
          problemGoal: { select: { externalCode: true } },
          beforeImage: { select: { externalCode: true } },
          afterImage: { select: { externalCode: true } },
          reviewImage: { select: { externalCode: true } },
          taskReminderImage: { select: { externalCode: true } },
        },
      });
      if (!r) return null;
      return this.mapActionPlan(r);
    });
  }

  async getActionPlanById(id: string): Promise<ActionPlanRecord | null> {
    return this.runQuery("getActionPlanById", async () => {
      const r = await this.prisma.actionPlanTemplate.findUnique({
        where: { externalCode: id },
        include: {
          problemGoal: { select: { externalCode: true } },
          beforeImage: { select: { externalCode: true } },
          afterImage: { select: { externalCode: true } },
          reviewImage: { select: { externalCode: true } },
          taskReminderImage: { select: { externalCode: true } },
        },
      });
      if (!r) return null;
      return this.mapActionPlan(r);
    });
  }

  private mapResource(r: {
    id: string;
    externalCode: string | null;
    title: string;
    description: string | null;
    resourceTypeId: number;
    status: number;
    resourceType: { code: string };
    tool: {
      id: string;
      externalCode: string | null;
      instructions: string | null;
      fileUrl: string | null;
      expectedOutcome: string | null;
    } | null;
    video: {
      id: string;
      externalCode: string | null;
      videoUrl: string | null;
      duration: number | null;
      thumbnailExternalCode: string | null;
      thumbnailUrl: string | null;
      thumbnailResource: {
        id: string;
        externalCode: string | null;
        title: string;
        description: string | null;
      } | null;
    } | null;
  }): ResourceRecord {
    const base: ResourceRecord = {
      id: r.externalCode ?? r.id,
      title: r.title,
      description: r.description,
      typeId: r.resourceTypeId,
      type: r.resourceType.code,
      isActive: r.status === 1,
    };
    if (r.tool) {
      base.tool = {
        id: r.tool.externalCode ?? r.tool.id,
        instructions: r.tool.instructions,
        fileUrl: r.tool.fileUrl,
        expectedOutcome: r.tool.expectedOutcome,
      };
    }
    if (r.video && r.video.thumbnailResource) {
      base.video = {
        id: r.video.externalCode ?? r.video.id,
        url: r.video.videoUrl,
        duration: r.video.duration,
        thumbnail: {
          id:
            r.video.thumbnailExternalCode ??
            r.video.thumbnailResource.externalCode ??
            r.video.thumbnailResource.id,
          resourceId:
            r.video.thumbnailResource.externalCode ?? r.video.thumbnailResource.id,
          title: r.video.thumbnailResource.title,
          description: r.video.thumbnailResource.description,
          url: r.video.thumbnailUrl,
        },
      };
    }
    return base;
  }

  private mapActionPlan(r: {
    externalCode: string;
    suggestedAction: string;
    suggestedTimeframeText: string | null;
    achievementValidationExample: string | null;
    motivationalMessage: string | null;
    customOnscreenMessage: string | null;
    taskSavedWithoutReminderMessage: string | null;
    taskSavedWithReminderMessage: string | null;
    problemGoal: { externalCode: string };
    beforeImage: { externalCode: string | null } | null;
    afterImage: { externalCode: string | null } | null;
    reviewImage: { externalCode: string | null } | null;
    taskReminderImage: { externalCode: string | null } | null;
  }): ActionPlanRecord {
    return {
      id: r.externalCode,
      problemGoalId: r.problemGoal.externalCode,
      suggestedAction: r.suggestedAction,
      suggestedTimeframeText: r.suggestedTimeframeText,
      achievementValidationExample: r.achievementValidationExample,
      beforeActionImageResourceId: r.beforeImage?.externalCode ?? null,
      afterActionImageResourceId: r.afterImage?.externalCode ?? null,
      motivationalMessage: r.motivationalMessage,
      reviewImageResourceId: r.reviewImage?.externalCode ?? null,
      taskReminderImageResourceId: r.taskReminderImage?.externalCode ?? null,
      customOnscreenMessage: r.customOnscreenMessage,
      taskSavedWithoutReminderMessage: r.taskSavedWithoutReminderMessage,
      taskSavedWithReminderMessage: r.taskSavedWithReminderMessage,
    };
  }
}
