import { PrismaClient } from "@prisma/client";
import { loadWorkbookFile, resolveWorkbookDir } from "./seed";

export interface TableVerificationResult {
  table: string;
  sourceFile: string;
  expectedUnique: number;
  dbTotal: number;
  missingCodes: string[];
  ok: boolean;
}

export interface VerificationReport {
  ok: boolean;
  workbookDir: string;
  tables: TableVerificationResult[];
  integrityErrors: string[];
}

function uniqueCodes(rows: Array<Record<string, unknown>>, key: string): string[] {
  const seen = new Set<string>();
  for (const row of rows) {
    const val = row[key];
    if (typeof val === "string" && val.trim().length > 0) {
      seen.add(val);
    }
  }
  return [...seen];
}

export async function verifyWorkbookDatabase(
  prisma: PrismaClient,
  options?: { workbookDir?: string },
): Promise<VerificationReport> {
  const workbookDir = resolveWorkbookDir(options?.workbookDir);
  const problemRows = loadWorkbookFile(workbookDir, "problem-master.json");
  const goalRows = loadWorkbookFile(workbookDir, "goals.json");
  const questionRows = loadWorkbookFile(workbookDir, "scenario-questions.json");
  const toolRows = loadWorkbookFile(workbookDir, "practical-tools.json");
  const videoRows = loadWorkbookFile(workbookDir, "videos.json");
  const actionPlanRows = loadWorkbookFile(workbookDir, "action-plans.json");
  const completionRows = loadWorkbookFile(workbookDir, "completion.json");

  const tables: TableVerificationResult[] = [];
  const integrityErrors: string[] = [];

  const checkCodes = (
    table: string,
    sourceFile: string,
    expected: string[],
    actualCodes: Array<string | null>,
  ) => {
    const actualSet = new Set(actualCodes.filter((c): c is string => Boolean(c)));
    const missingCodes = expected.filter((code) => !actualSet.has(code));
    tables.push({
      table,
      sourceFile,
      expectedUnique: expected.length,
      dbTotal: actualCodes.length,
      missingCodes,
      ok: missingCodes.length === 0 && actualCodes.length >= expected.length,
    });
  };

  const [
    l1,
    l2,
    l3,
    l4,
    goals,
    problemGoals,
    questions,
    optionsCount,
    goalQuestions,
    resources,
    tools,
    videos,
    goalResources,
    actionPlans,
    resourceTypes,
  ] = await Promise.all([
    prisma.level1LifeArea.findMany({ select: { externalCode: true } }),
    prisma.level2NeedDimension.findMany({ select: { externalCode: true } }),
    prisma.level3ProblemArea.findMany({ select: { externalCode: true } }),
    prisma.level4Problem.findMany({ select: { externalCode: true } }),
    prisma.goal.findMany({ select: { externalCode: true } }),
    prisma.level4ProblemGoal.findMany({ select: { externalCode: true } }),
    prisma.scenarioQuestion.findMany({
      select: {
        externalCode: true,
        bestOptionKey: true,
        options: { select: { optionKey: true } },
      },
    }),
    prisma.scenarioQuestionOption.count(),
    prisma.level4GoalQuestion.findMany({ select: { externalCode: true } }),
    prisma.resource.findMany({ select: { externalCode: true } }),
    prisma.tool.findMany({ select: { externalCode: true } }),
    prisma.video.findMany({
      select: { externalCode: true, thumbnailResourceId: true, thumbnailExternalCode: true },
    }),
    prisma.level4GoalResource.findMany({ select: { externalCode: true } }),
    prisma.actionPlanTemplate.findMany({
      select: {
        externalCode: true,
        beforeActionImageResourceId: true,
        afterActionImageResourceId: true,
        reviewImageResourceId: true,
        taskReminderImageResourceId: true,
      },
    }),
    prisma.resourceType.findMany({ select: { id: true, code: true } }),
  ]);

  checkCodes("level_1_life_areas", "problem-master.json", uniqueCodes(problemRows, "Level 1 ID"), l1.map((r) => r.externalCode));
  checkCodes("level_2_need_dimensions", "problem-master.json", uniqueCodes(problemRows, "Level 2 ID"), l2.map((r) => r.externalCode));
  checkCodes("level_3_problem_areas", "problem-master.json", uniqueCodes(problemRows, "Level 3 ID"), l3.map((r) => r.externalCode));
  checkCodes("level_4_problems", "problem-master.json", uniqueCodes(problemRows, "Level 4 Problem ID"), l4.map((r) => r.externalCode));
  checkCodes("goals", "goals.json", uniqueCodes(goalRows, "Goal ID"), goals.map((r) => r.externalCode));
  checkCodes("level_4_problem_goals", "goals.json", uniqueCodes(goalRows, "Level 4–Goal ID"), problemGoals.map((r) => r.externalCode));
  checkCodes("scenario_questions", "scenario-questions.json", uniqueCodes(questionRows, "Question ID"), questions.map((r) => r.externalCode));

  const expectedOptions = uniqueCodes(questionRows, "Question ID").length * 4;
  tables.push({
    table: "scenario_question_options",
    sourceFile: "scenario-questions.json",
    expectedUnique: expectedOptions,
    dbTotal: optionsCount,
    missingCodes: optionsCount < expectedOptions ? [`Expected >= ${expectedOptions}, found ${optionsCount}`] : [],
    ok: optionsCount >= expectedOptions,
  });

  checkCodes("level_4_goal_questions", "scenario-questions.json", uniqueCodes(questionRows, "Question Mapping ID"), goalQuestions.map((r) => r.externalCode));

  const expectedResourceCodes = [
    ...new Set([
      ...uniqueCodes(toolRows, "Resource ID"),
      ...uniqueCodes(videoRows, "Resource ID"),
      ...uniqueCodes(videoRows, "Thumbnail Resource ID"),
      ...uniqueCodes(actionPlanRows, "Before Action Is Set Image Resource ID"),
      ...uniqueCodes(actionPlanRows, "After Action Is Set Image Resource ID"),
      ...uniqueCodes(actionPlanRows, "Action Plan Review Image Resource ID"),
      ...uniqueCodes(completionRows, "Task and Reminder Image Resource ID"),
    ]),
  ];
  checkCodes(
    "resources",
    "practical-tools.json + videos.json + action-plans.json + completion.json",
    expectedResourceCodes,
    resources.map((r) => r.externalCode),
  );
  checkCodes("tools", "practical-tools.json", uniqueCodes(toolRows, "Tool ID"), tools.map((r) => r.externalCode));
  checkCodes("videos", "videos.json", uniqueCodes(videoRows, "Video ID"), videos.map((r) => r.externalCode));
  checkCodes(
    "level_4_goal_resources",
    "practical-tools.json + videos.json",
    [...new Set([...uniqueCodes(toolRows, "Resource Mapping ID"), ...uniqueCodes(videoRows, "Resource Mapping ID")])],
    goalResources.map((r) => r.externalCode),
  );
  checkCodes(
    "action_plan_templates",
    "action-plans.json + completion.json",
    uniqueCodes(actionPlanRows, "Action Plan Template ID"),
    actionPlans.map((r) => r.externalCode),
  );

  // Integrity checks
  const requiredTypes = new Set(["VIDEO", "TOOL", "THUMBNAIL", "IMAGE"]);
  for (const code of requiredTypes) {
    if (!resourceTypes.some((rt) => rt.code === code)) {
      integrityErrors.push(`Missing required ResourceType code "${code}"`);
    }
  }

  for (const q of questions) {
    if (q.options.length < 4) {
      integrityErrors.push(`ScenarioQuestion "${q.externalCode}" has only ${q.options.length} options (expected 4)`);
    }
    if (!q.options.some((o) => o.optionKey === q.bestOptionKey)) {
      integrityErrors.push(`ScenarioQuestion "${q.externalCode}" bestOptionKey "${q.bestOptionKey}" not found in options`);
    }
  }

  for (const v of videos) {
    if (!v.thumbnailResourceId || !v.thumbnailExternalCode) {
      integrityErrors.push(`Video "${v.externalCode}" is missing thumbnail metadata`);
    }
  }

  for (const ap of actionPlans) {
    if (!ap.beforeActionImageResourceId || !ap.afterActionImageResourceId || !ap.reviewImageResourceId || !ap.taskReminderImageResourceId) {
      integrityErrors.push(`ActionPlanTemplate "${ap.externalCode}" is missing one or more image resource references`);
    }
  }

  const ok = tables.every((t) => t.ok) && integrityErrors.length === 0;
  return { ok, workbookDir, tables, integrityErrors };
}

async function main(): Promise<void> {
  if (!process.env.CONTENT_DATABASE_URL) {
    throw new Error(
      "CONTENT_DATABASE_URL is required to run database verification.",
    );
  }
  const prisma = new PrismaClient();
  try {
    const report = await verifyWorkbookDatabase(prisma);
    console.log(JSON.stringify(report, null, 2));
    if (!report.ok) {
      process.exitCode = 1;
    }
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  main().catch((err) => {
    console.error("[verify] Failed:", err);
    process.exit(1);
  });
}
