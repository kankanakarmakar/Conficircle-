import fs from "fs";
import path from "path";
import { PrismaClient } from "@prisma/client";

type WorkbookValue = string | number | boolean | null;
type WorkbookRow = Record<string, WorkbookValue>;

export interface TableImportStats {
  table: string;
  sourceFile: string;
  sourceRecords: number;
  created: number;
  updated: number;
  skipped: number;
  failed: number;
  dbTotal: number;
}

export interface SeedReport {
  workbookDir: string;
  filesDiscovered: string[];
  tables: TableImportStats[];
}

const EXPECTED_FILES = [
  "action-plans.json",
  "completion.json",
  "goals.json",
  "practical-tools.json",
  "problem-master.json",
  "scenario-questions.json",
  "videos.json",
] as const;

const RESOURCE_TYPES: Array<{ id: number; code: string; name: string }> = [
  { id: 1, code: "VIDEO", name: "Video" },
  { id: 2, code: "TOOL", name: "Practical Tool" },
  { id: 10, code: "THUMBNAIL", name: "Thumbnail" },
  { id: 11, code: "IMAGE", name: "Image" },
];

const DEFAULT_BATCH_SIZE = 20;
const TX_OPTIONS = { maxWait: 20_000, timeout: 60_000 };

export function resolveWorkbookDir(explicitDir?: string): string {
  const candidates = [
    explicitDir,
    path.resolve(__dirname, "../src/mock-data/workbook"),
    path.resolve(__dirname, "../../src/mock-data/workbook"),
    path.resolve(__dirname, "../mock-data/workbook"),
    path.resolve(process.cwd(), "src/mock-data/workbook"),
    path.resolve(process.cwd(), "dist/mock-data/workbook"),
  ].filter((candidate): candidate is string => Boolean(candidate));

  for (const dir of candidates) {
    if (fs.existsSync(dir) && fs.statSync(dir).isDirectory()) {
      return dir;
    }
  }
  throw new Error(
    `Unable to locate workbook JSON directory. Checked: ${candidates.join(", ")}`,
  );
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function loadWorkbookFile(workbookDir: string, filename: string): WorkbookRow[] {
  const filePath = path.join(workbookDir, filename);
  if (!fs.existsSync(filePath)) {
    throw new Error(`Required workbook file missing: ${filePath}`);
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(fs.readFileSync(filePath, "utf8"));
  } catch (err) {
    throw new Error(`Invalid JSON in ${filename}: ${String(err)}`);
  }
  if (!Array.isArray(parsed)) {
    throw new Error(`${filename}: expected top-level JSON array`);
  }
  return parsed.map((entry, idx) => {
    if (!isRecord(entry)) {
      throw new Error(`${filename} [row ${idx + 1}]: expected JSON object`);
    }
    return entry as WorkbookRow;
  });
}

function requiredText(row: WorkbookRow, key: string, ctx: string): string {
  const val = row[key];
  if (typeof val !== "string" || val.trim().length === 0) {
    throw new Error(`${ctx}: missing or empty required field "${key}"`);
  }
  return val;
}

function optionalText(row: WorkbookRow, key: string, ctx: string): string | null {
  const val = row[key];
  if (val === null || val === undefined || val === "") return null;
  if (typeof val !== "string") {
    throw new Error(`${ctx}: optional field "${key}" must be a string or null`);
  }
  return val;
}

function integerValue(row: WorkbookRow, key: string, ctx: string): number {
  const val = row[key];
  if (
    val === null ||
    val === undefined ||
    (typeof val === "string" && val.trim().length === 0) ||
    (typeof val !== "string" && typeof val !== "number")
  ) {
    throw new Error(`${ctx}: field "${key}" must be an integer`);
  }
  const num = typeof val === "number" ? val : Number(val);
  if (!Number.isInteger(num)) {
    throw new Error(`${ctx}: field "${key}" must be an integer (got "${String(val)}")`);
  }
  return num;
}

function booleanValue(row: WorkbookRow, key: string, ctx: string): boolean {
  const val = row[key];
  if (typeof val === "boolean") return val;
  if (val === 1 || val === "1") return true;
  if (val === 0 || val === "0") return false;
  throw new Error(`${ctx}: field "${key}" must be boolean/0/1 (got "${String(val)}")`);
}

function chunk<T>(items: T[], size: number): T[][] {
  const result: T[][] = [];
  for (let i = 0; i < items.length; i += size) {
    result.push(items.slice(i, i + size));
  }
  return result;
}

function uniqueOrdered<T>(
  items: T[],
  keyOf: (item: T) => string,
  label: string,
): T[] {
  const seen = new Map<string, T>();
  const out: T[] = [];
  for (const item of items) {
    const key = keyOf(item);
    const prev = seen.get(key);
    if (prev) {
      if (JSON.stringify(prev) !== JSON.stringify(item)) {
        throw new Error(`Conflicting duplicate ${label} "${key}" in workbook`);
      }
      continue;
    }
    seen.set(key, item);
    out.push(item);
  }
  return out;
}

function firstOccurrenceOrders<T>(rows: T[], keyOf: (row: T) => string): number[] {
  const orderByKey = new Map<string, number>();
  return rows.map((row) => {
    const key = keyOf(row);
    let order = orderByKey.get(key);
    if (order === undefined) {
      order = orderByKey.size + 1;
      orderByKey.set(key, order);
    }
    return order;
  });
}

function newStats(table: string, sourceFile: string, sourceRecords: number): TableImportStats {
  return {
    table,
    sourceFile,
    sourceRecords,
    created: 0,
    updated: 0,
    skipped: 0,
    failed: 0,
    dbTotal: 0,
  };
}

export async function seedWorkbookData(
  prisma: PrismaClient,
  options?: { workbookDir?: string; batchSize?: number },
): Promise<SeedReport> {
  const workbookDir = resolveWorkbookDir(options?.workbookDir);
  const batchSize = options?.batchSize ?? DEFAULT_BATCH_SIZE;

  const filesDiscovered = fs
    .readdirSync(workbookDir)
    .filter((file) => file.endsWith(".json"))
    .sort();

  const unexpectedFiles = filesDiscovered.filter(
    (file) => !(EXPECTED_FILES as readonly string[]).includes(file),
  );
  if (unexpectedFiles.length > 0) {
    throw new Error(
      `Unmapped workbook JSON files found in ${workbookDir}: ${unexpectedFiles.join(", ")}. Map them explicitly before seeding.`,
    );
  }

  // 1. Load & validate all source JSON files before writing to DB
  const problemRows = loadWorkbookFile(workbookDir, "problem-master.json");
  const goalRows = loadWorkbookFile(workbookDir, "goals.json");
  const questionRows = loadWorkbookFile(workbookDir, "scenario-questions.json");
  const toolRows = loadWorkbookFile(workbookDir, "practical-tools.json");
  const videoRows = loadWorkbookFile(workbookDir, "videos.json");
  const actionPlanRows = loadWorkbookFile(workbookDir, "action-plans.json");
  const completionRows = loadWorkbookFile(workbookDir, "completion.json");

  const l1Orders = firstOccurrenceOrders(problemRows, (r) =>
    requiredText(r, "Level 1 ID", "problem-master.json"),
  );
  const l2Orders = firstOccurrenceOrders(problemRows, (r) =>
    requiredText(r, "Level 2 ID", "problem-master.json"),
  );
  const l3Orders = firstOccurrenceOrders(problemRows, (r) =>
    requiredText(r, "Level 3 ID", "problem-master.json"),
  );

  const l1Records = uniqueOrdered(
    problemRows.map((row, idx) => {
      const ctx = `problem-master.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Level 1 ID", ctx),
        name: requiredText(row, "Level 1 · Life Area", ctx),
        description: null as string | null,
        displayOrder: l1Orders[idx],
        isActive: true,
      };
    }),
    (r) => r.externalCode,
    "Level1LifeArea",
  );

  const l2Records = uniqueOrdered(
    problemRows.map((row, idx) => {
      const ctx = `problem-master.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Level 2 ID", ctx),
        level1Code: requiredText(row, "Level 1 ID", ctx),
        name: requiredText(row, "Level 2 · Need Dimension", ctx),
        description: null as string | null,
        displayOrder: l2Orders[idx],
        isActive: true,
      };
    }),
    (r) => r.externalCode,
    "Level2NeedDimension",
  );

  const l3Records = uniqueOrdered(
    problemRows.map((row, idx) => {
      const ctx = `problem-master.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Level 3 ID", ctx),
        level2Code: requiredText(row, "Level 2 ID", ctx),
        name: requiredText(row, "Level 3 · Problem Area", ctx),
        description: null as string | null,
        displayOrder: l3Orders[idx],
        isActive: true,
      };
    }),
    (r) => r.externalCode,
    "Level3ProblemArea",
  );

  const l4Records = uniqueOrdered(
    problemRows.map((row, idx) => {
      const ctx = `problem-master.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Level 4 Problem ID", ctx),
        level3Code: requiredText(row, "Level 3 ID", ctx),
        title: requiredText(row, "Level 4 - Problem Title", ctx),
        problemStatement: requiredText(row, "Level 4 - Problem Statement", ctx),
        introduction: optionalText(row, "Introduction", ctx),
        keyTakeaway: optionalText(row, "Key Takeaway", ctx),
        illustrationResourceCode: optionalText(row, "Illustration Reference", ctx),
        goalSelectionRequired: booleanValue(row, "Goal Selection Required?", ctx),
        displayOrder: integerValue(row, "Display Order", ctx),
        isActive: booleanValue(row, "Is Active", ctx),
      };
    }),
    (r) => r.externalCode,
    "Level4Problem",
  );

  const goalRecords = uniqueOrdered(
    goalRows.map((row, idx) => {
      const ctx = `goals.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Goal ID", ctx),
        goalStatement: requiredText(row, "Goal Option", ctx),
        goalFocus: requiredText(row, "Goal Focus", ctx),
      };
    }),
    (r) => r.externalCode,
    "Goal",
  );

  const problemGoalRecords = uniqueOrdered(
    goalRows.map((row, idx) => {
      const ctx = `goals.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Level 4–Goal ID", ctx),
        problemCode: requiredText(row, "Problem ID", ctx),
        goalCode: requiredText(row, "Goal ID", ctx),
        goalSlot: integerValue(row, "Goal Slot", ctx),
        isDefault: booleanValue(row, "Default Goal", ctx),
        isActive: booleanValue(row, "Goal Is Active", ctx),
      };
    }),
    (r) => r.externalCode,
    "Level4ProblemGoal",
  );

  const questionRecords = uniqueOrdered(
    questionRows.map((row, idx) => {
      const ctx = `scenario-questions.json [row ${idx + 1}]`;
      const externalCode = requiredText(row, "Question ID", ctx);
      const options = (["A", "B", "C", "D"] as const).map((key) => ({
        optionKey: key,
        optionText: requiredText(row, `Option ${key}`, ctx),
      }));
      const bestOptionKey = requiredText(row, "Best Answer", ctx);
      if (!options.some((o) => o.optionKey === bestOptionKey)) {
        throw new Error(`${ctx}: Best Answer "${bestOptionKey}" does not match any option`);
      }
      return {
        externalCode,
        questionText: requiredText(row, "Question", ctx),
        bestOptionKey,
        rightAnswerMessage: optionalText(row, "Right Answer Message", ctx),
        wrongAnswerMessage: optionalText(row, "Wrong Answer Message", ctx),
        keyTakeaway: optionalText(row, "Key Takeaway", ctx),
        fixedOptionOrder: booleanValue(row, "Fixed Option Order", ctx),
        isActive: booleanValue(row, "Question Is Active", ctx),
        options,
      };
    }),
    (r) => r.externalCode,
    "ScenarioQuestion",
  );

  const goalQuestionRecords = uniqueOrdered(
    questionRows.map((row, idx) => {
      const ctx = `scenario-questions.json [row ${idx + 1}]`;
      return {
        externalCode: requiredText(row, "Question Mapping ID", ctx),
        problemGoalCode: requiredText(row, "Level 4–Goal ID", ctx),
        questionCode: requiredText(row, "Question ID", ctx),
        displayOrder: integerValue(row, "Display Order", ctx),
        isActive: booleanValue(row, "Mapping Is Active", ctx),
      };
    }),
    (r) => r.externalCode,
    "Level4GoalQuestion",
  );

  const resourceMap = new Map<
    string,
    {
      externalCode: string;
      title: string;
      description: string | null;
      resourceTypeId: number;
      status: number;
    }
  >();

  const registerResource = (
    record: {
      externalCode: string;
      title: string;
      description: string | null;
      resourceTypeId: number;
      status: number;
    },
    ctx: string,
  ) => {
    const existing = resourceMap.get(record.externalCode);
    if (existing) {
      if (JSON.stringify(existing) !== JSON.stringify(record)) {
        throw new Error(`${ctx}: conflicting Resource "${record.externalCode}"`);
      }
      return;
    }
    resourceMap.set(record.externalCode, record);
  };

  const toolRecords = uniqueOrdered(
    toolRows.map((row, idx) => {
      const ctx = `practical-tools.json [row ${idx + 1}]`;
      const externalCode = requiredText(row, "Tool ID", ctx);
      const resourceCode = requiredText(row, "Resource ID", ctx);
      const isActive = booleanValue(row, "Resource Is Active", ctx);
      registerResource(
        {
          externalCode: resourceCode,
          title: requiredText(row, "Tool Name", ctx),
          description: optionalText(row, "Description", ctx),
          resourceTypeId: integerValue(row, "Resource Type ID", ctx),
          status: isActive ? 1 : 0,
        },
        ctx,
      );
      return {
        externalCode,
        resourceCode,
        instructions: optionalText(row, "Instructions", ctx),
        fileUrl: optionalText(row, "File / URL", ctx),
        expectedOutcome: optionalText(row, "Expected Outcome", ctx),
      };
    }),
    (r) => r.externalCode,
    "Tool",
  );

  const videoRecords = uniqueOrdered(
    videoRows.map((row, idx) => {
      const ctx = `videos.json [row ${idx + 1}]`;
      const externalCode = requiredText(row, "Video ID", ctx);
      const resourceCode = requiredText(row, "Resource ID", ctx);
      const thumbResourceCode = requiredText(row, "Thumbnail Resource ID", ctx);
      const videoActive = booleanValue(row, "Video Resource Is Active", ctx);
      const thumbActive = booleanValue(row, "Thumbnail Resource Is Active", ctx);

      registerResource(
        {
          externalCode: resourceCode,
          title: requiredText(row, "Video Title", ctx),
          description: optionalText(row, "Description", ctx),
          resourceTypeId: integerValue(row, "Resource Type ID", ctx),
          status: videoActive ? 1 : 0,
        },
        ctx,
      );

      registerResource(
        {
          externalCode: thumbResourceCode,
          title: requiredText(row, "Thumbnail Title", ctx),
          description: optionalText(row, "Thumbnail Description", ctx),
          resourceTypeId: integerValue(row, "Thumbnail Resource Type ID", ctx),
          status: thumbActive ? 1 : 0,
        },
        ctx,
      );

      return {
        externalCode,
        resourceCode,
        videoUrl: optionalText(row, "Video URL", ctx),
        duration: null as number | null,
        thumbnailResourceCode: thumbResourceCode,
        thumbnailExternalCode: requiredText(row, "Thumbnail ID", ctx),
        thumbnailUrl: optionalText(row, "Thumbnail URL", ctx),
      };
    }),
    (r) => r.externalCode,
    "Video",
  );

  const goalResourceRecords = uniqueOrdered(
    [
      ...toolRows.map((row, idx) => {
        const ctx = `practical-tools.json [row ${idx + 1}]`;
        return {
          externalCode: requiredText(row, "Resource Mapping ID", ctx),
          problemGoalCode: requiredText(row, "Level 4–Goal ID", ctx),
          resourceCode: requiredText(row, "Resource ID", ctx),
          displayOrder: integerValue(row, "Display Order", ctx),
          isActive: booleanValue(row, "Mapping Is Active", ctx),
        };
      }),
      ...videoRows.map((row, idx) => {
        const ctx = `videos.json [row ${idx + 1}]`;
        return {
          externalCode: requiredText(row, "Resource Mapping ID", ctx),
          problemGoalCode: requiredText(row, "Level 4–Goal ID", ctx),
          resourceCode: requiredText(row, "Resource ID", ctx),
          displayOrder: integerValue(row, "Display Order", ctx),
          isActive: booleanValue(row, "Mapping Is Active", ctx),
        };
      }),
    ],
    (r) => r.externalCode,
    "Level4GoalResource",
  );

  const completionByTemplateId = new Map<string, WorkbookRow>();
  completionRows.forEach((row, idx) => {
    const ctx = `completion.json [row ${idx + 1}]`;
    const id = requiredText(row, "Action Plan Template ID", ctx);
    if (completionByTemplateId.has(id)) {
      throw new Error(`${ctx}: duplicate Action Plan Template ID "${id}"`);
    }
    completionByTemplateId.set(id, row);
  });

  const registerImagePlaceholder = (
    code: string | null,
    brief: string | null,
  ) => {
    if (!code) return;
    if (!resourceMap.has(code)) {
      // Status 0 = pending image asset referenced by ActionPlanTemplate FK;
      // excluded from active GET /resources (status = 1) to match mock contract.
      resourceMap.set(code, {
        externalCode: code,
        title: code,
        description: brief,
        resourceTypeId: 11,
        status: 0,
      });
    }
  };

  const actionPlanRecords = uniqueOrdered(
    actionPlanRows.map((row, idx) => {
      const ctx = `action-plans.json [row ${idx + 1}]`;
      const externalCode = requiredText(row, "Action Plan Template ID", ctx);
      const problemGoalCode = requiredText(row, "Level 4–Goal ID", ctx);
      const completion = completionByTemplateId.get(externalCode);
      if (!completion) {
        throw new Error(`${ctx}: missing matching completion.json record for "${externalCode}"`);
      }
      const completionGoalCode = requiredText(
        completion,
        "Level 4–Goal ID",
        `completion.json (${externalCode})`,
      );
      if (completionGoalCode !== problemGoalCode) {
        throw new Error(
          `${ctx}: Level 4–Goal ID mismatch between action-plans.json ("${problemGoalCode}") and completion.json ("${completionGoalCode}")`,
        );
      }

      const beforeCode = optionalText(row, "Before Action Is Set Image Resource ID", ctx);
      const afterCode = optionalText(row, "After Action Is Set Image Resource ID", ctx);
      const reviewCode = optionalText(row, "Action Plan Review Image Resource ID", ctx);
      const taskReminderCode = optionalText(
        completion,
        "Task and Reminder Image Resource ID",
        `completion.json (${externalCode})`,
      );

      registerImagePlaceholder(beforeCode, optionalText(row, "Before Image Brief", ctx));
      registerImagePlaceholder(afterCode, optionalText(row, "After Image Brief", ctx));
      registerImagePlaceholder(reviewCode, optionalText(row, "Review Image Brief", ctx));
      registerImagePlaceholder(
        taskReminderCode,
        optionalText(completion, "Task and Reminder Image Brief", `completion.json (${externalCode})`),
      );

      return {
        externalCode,
        problemGoalCode,
        suggestedAction: requiredText(row, "Suggested Action", ctx),
        suggestedTimeframeText: optionalText(row, "Suggested Timeframe Text", ctx),
        achievementValidationExample: optionalText(row, "Achievement Validation Example", ctx),
        beforeCode,
        afterCode,
        motivationalMessage: optionalText(row, "Motivational Message", ctx),
        reviewCode,
        taskReminderCode,
        customOnscreenMessage: optionalText(
          completion,
          "Custom Onscreen Message",
          `completion.json (${externalCode})`,
        ),
        taskSavedWithoutReminderMessage: optionalText(
          completion,
          "Task Saved Without Reminder Message",
          `completion.json (${externalCode})`,
        ),
        taskSavedWithReminderMessage: optionalText(
          completion,
          "Task Saved With Reminder Message",
          `completion.json (${externalCode})`,
        ),
      };
    }),
    (r) => r.externalCode,
    "ActionPlanTemplate",
  );

  const resourceRecords = [...resourceMap.values()];

  // 2. Import in strict dependency order using idempotent diff-based upserts
  const stats: TableImportStats[] = [];

  // 2.1 ResourceType
  const rtStats = newStats("resource_types", "practical-tools.json + videos.json + action-plans.json", RESOURCE_TYPES.length);
  await prisma.$transaction(async (tx) => {
    for (const rt of RESOURCE_TYPES) {
      const existing = await tx.resourceType.findUnique({ where: { id: rt.id } });
      if (!existing) {
        await tx.resourceType.create({ data: { id: rt.id, code: rt.code, name: rt.name, isActive: true } });
        rtStats.created++;
      } else if (existing.code === rt.code && existing.name === rt.name && existing.isActive) {
        rtStats.skipped++;
      } else {
        await tx.resourceType.update({ where: { id: rt.id }, data: { code: rt.code, name: rt.name, isActive: true } });
        rtStats.updated++;
      }
    }
  }, TX_OPTIONS);
  rtStats.dbTotal = await prisma.resourceType.count();
  stats.push(rtStats);

  // 2.2 Level1LifeArea
  const l1IdByCode = new Map<string, string>();
  const l1Stats = newStats("level_1_life_areas", "problem-master.json", l1Records.length);
  for (const batch of chunk(l1Records, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const existing = await tx.level1LifeArea.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.level1LifeArea.create({ data: rec });
          l1IdByCode.set(rec.externalCode, created.id);
          l1Stats.created++;
        } else {
          l1IdByCode.set(rec.externalCode, existing.id);
          if (
            existing.name === rec.name &&
            existing.description === rec.description &&
            existing.displayOrder === rec.displayOrder &&
            existing.isActive === rec.isActive
          ) {
            l1Stats.skipped++;
          } else {
            await tx.level1LifeArea.update({ where: { id: existing.id }, data: rec });
            l1Stats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  l1Stats.dbTotal = await prisma.level1LifeArea.count();
  stats.push(l1Stats);

  // 2.3 Level2NeedDimension
  const l2IdByCode = new Map<string, string>();
  const l2Stats = newStats("level_2_need_dimensions", "problem-master.json", l2Records.length);
  for (const batch of chunk(l2Records, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level1Id = l1IdByCode.get(rec.level1Code);
        if (!level1Id) throw new Error(`Level2 "${rec.externalCode}" references unknown Level1 "${rec.level1Code}"`);
        const data = {
          externalCode: rec.externalCode,
          level1Id,
          name: rec.name,
          description: rec.description,
          displayOrder: rec.displayOrder,
          isActive: rec.isActive,
        };
        const existing = await tx.level2NeedDimension.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.level2NeedDimension.create({ data });
          l2IdByCode.set(rec.externalCode, created.id);
          l2Stats.created++;
        } else {
          l2IdByCode.set(rec.externalCode, existing.id);
          if (
            existing.level1Id === data.level1Id &&
            existing.name === data.name &&
            existing.description === data.description &&
            existing.displayOrder === data.displayOrder &&
            existing.isActive === data.isActive
          ) {
            l2Stats.skipped++;
          } else {
            await tx.level2NeedDimension.update({ where: { id: existing.id }, data });
            l2Stats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  l2Stats.dbTotal = await prisma.level2NeedDimension.count();
  stats.push(l2Stats);

  // 2.4 Level3ProblemArea
  const l3IdByCode = new Map<string, string>();
  const l3Stats = newStats("level_3_problem_areas", "problem-master.json", l3Records.length);
  for (const batch of chunk(l3Records, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level2Id = l2IdByCode.get(rec.level2Code);
        if (!level2Id) throw new Error(`Level3 "${rec.externalCode}" references unknown Level2 "${rec.level2Code}"`);
        const data = {
          externalCode: rec.externalCode,
          level2Id,
          name: rec.name,
          description: rec.description,
          displayOrder: rec.displayOrder,
          isActive: rec.isActive,
        };
        const existing = await tx.level3ProblemArea.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.level3ProblemArea.create({ data });
          l3IdByCode.set(rec.externalCode, created.id);
          l3Stats.created++;
        } else {
          l3IdByCode.set(rec.externalCode, existing.id);
          if (
            existing.level2Id === data.level2Id &&
            existing.name === data.name &&
            existing.description === data.description &&
            existing.displayOrder === data.displayOrder &&
            existing.isActive === data.isActive
          ) {
            l3Stats.skipped++;
          } else {
            await tx.level3ProblemArea.update({ where: { id: existing.id }, data });
            l3Stats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  l3Stats.dbTotal = await prisma.level3ProblemArea.count();
  stats.push(l3Stats);

  // 2.5 Level4Problem
  const l4IdByCode = new Map<string, string>();
  const l4Stats = newStats("level_4_problems", "problem-master.json", l4Records.length);
  for (const batch of chunk(l4Records, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level3Id = l3IdByCode.get(rec.level3Code);
        if (!level3Id) throw new Error(`Level4 "${rec.externalCode}" references unknown Level3 "${rec.level3Code}"`);
        const data = {
          externalCode: rec.externalCode,
          level3Id,
          title: rec.title,
          problemStatement: rec.problemStatement,
          introduction: rec.introduction,
          keyTakeaway: rec.keyTakeaway,
          illustrationResourceCode: rec.illustrationResourceCode,
          goalSelectionRequired: rec.goalSelectionRequired,
          displayOrder: rec.displayOrder,
          isActive: rec.isActive,
        };
        const existing = await tx.level4Problem.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.level4Problem.create({ data });
          l4IdByCode.set(rec.externalCode, created.id);
          l4Stats.created++;
        } else {
          l4IdByCode.set(rec.externalCode, existing.id);
          if (
            existing.level3Id === data.level3Id &&
            existing.title === data.title &&
            existing.problemStatement === data.problemStatement &&
            existing.introduction === data.introduction &&
            existing.keyTakeaway === data.keyTakeaway &&
            existing.illustrationResourceCode === data.illustrationResourceCode &&
            existing.goalSelectionRequired === data.goalSelectionRequired &&
            existing.displayOrder === data.displayOrder &&
            existing.isActive === data.isActive
          ) {
            l4Stats.skipped++;
          } else {
            await tx.level4Problem.update({ where: { id: existing.id }, data });
            l4Stats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  l4Stats.dbTotal = await prisma.level4Problem.count();
  stats.push(l4Stats);

  // 2.6 Goal
  const goalIdByCode = new Map<string, string>();
  const goalStats = newStats("goals", "goals.json", goalRecords.length);
  for (const batch of chunk(goalRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const existing = await tx.goal.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.goal.create({ data: rec });
          goalIdByCode.set(rec.externalCode, created.id);
          goalStats.created++;
        } else {
          goalIdByCode.set(rec.externalCode, existing.id);
          if (existing.goalStatement === rec.goalStatement && existing.goalFocus === rec.goalFocus) {
            goalStats.skipped++;
          } else {
            await tx.goal.update({ where: { id: existing.id }, data: rec });
            goalStats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  goalStats.dbTotal = await prisma.goal.count();
  stats.push(goalStats);

  // 2.7 Level4ProblemGoal
  const pgIdByCode = new Map<string, string>();
  const pgStats = newStats("level_4_problem_goals", "goals.json", problemGoalRecords.length);
  for (const batch of chunk(problemGoalRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level4ProblemId = l4IdByCode.get(rec.problemCode);
        const goalId = goalIdByCode.get(rec.goalCode);
        if (!level4ProblemId) throw new Error(`ProblemGoal "${rec.externalCode}" references unknown Problem "${rec.problemCode}"`);
        if (!goalId) throw new Error(`ProblemGoal "${rec.externalCode}" references unknown Goal "${rec.goalCode}"`);
        const data = {
          externalCode: rec.externalCode,
          level4ProblemId,
          goalId,
          goalSlot: rec.goalSlot,
          isDefault: rec.isDefault,
          isActive: rec.isActive,
        };
        const existing = await tx.level4ProblemGoal.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.level4ProblemGoal.create({ data });
          pgIdByCode.set(rec.externalCode, created.id);
          pgStats.created++;
        } else {
          pgIdByCode.set(rec.externalCode, existing.id);
          if (
            existing.level4ProblemId === data.level4ProblemId &&
            existing.goalId === data.goalId &&
            existing.goalSlot === data.goalSlot &&
            existing.isDefault === data.isDefault &&
            existing.isActive === data.isActive
          ) {
            pgStats.skipped++;
          } else {
            await tx.level4ProblemGoal.update({ where: { id: existing.id }, data });
            pgStats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  pgStats.dbTotal = await prisma.level4ProblemGoal.count();
  stats.push(pgStats);

  // 2.8 ScenarioQuestion + ScenarioQuestionOption
  const qIdByCode = new Map<string, string>();
  const qStats = newStats("scenario_questions", "scenario-questions.json", questionRecords.length);
  const optStats = newStats(
    "scenario_question_options",
    "scenario-questions.json",
    questionRecords.reduce((sum, q) => sum + q.options.length, 0),
  );
  for (const batch of chunk(questionRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const data = {
          externalCode: rec.externalCode,
          questionText: rec.questionText,
          bestOptionKey: rec.bestOptionKey,
          rightAnswerMessage: rec.rightAnswerMessage,
          wrongAnswerMessage: rec.wrongAnswerMessage,
          keyTakeaway: rec.keyTakeaway,
          fixedOptionOrder: rec.fixedOptionOrder,
          isActive: rec.isActive,
        };
        let questionId: string;
        const existing = await tx.scenarioQuestion.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.scenarioQuestion.create({ data });
          questionId = created.id;
          qStats.created++;
        } else {
          questionId = existing.id;
          if (
            existing.questionText === data.questionText &&
            existing.bestOptionKey === data.bestOptionKey &&
            existing.rightAnswerMessage === data.rightAnswerMessage &&
            existing.wrongAnswerMessage === data.wrongAnswerMessage &&
            existing.keyTakeaway === data.keyTakeaway &&
            existing.fixedOptionOrder === data.fixedOptionOrder &&
            existing.isActive === data.isActive
          ) {
            qStats.skipped++;
          } else {
            await tx.scenarioQuestion.update({ where: { id: existing.id }, data });
            qStats.updated++;
          }
        }
        qIdByCode.set(rec.externalCode, questionId);

        for (const opt of rec.options) {
          const existingOpt = await tx.scenarioQuestionOption.findUnique({
            where: {
              scenarioQuestionId_optionKey: {
                scenarioQuestionId: questionId,
                optionKey: opt.optionKey,
              },
            },
          });
          if (!existingOpt) {
            await tx.scenarioQuestionOption.create({
              data: {
                scenarioQuestionId: questionId,
                optionKey: opt.optionKey,
                optionText: opt.optionText,
              },
            });
            optStats.created++;
          } else if (existingOpt.optionText === opt.optionText) {
            optStats.skipped++;
          } else {
            await tx.scenarioQuestionOption.update({
              where: { id: existingOpt.id },
              data: { optionText: opt.optionText },
            });
            optStats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  qStats.dbTotal = await prisma.scenarioQuestion.count();
  optStats.dbTotal = await prisma.scenarioQuestionOption.count();
  stats.push(qStats, optStats);

  // 2.9 Level4GoalQuestion
  const gqStats = newStats("level_4_goal_questions", "scenario-questions.json", goalQuestionRecords.length);
  for (const batch of chunk(goalQuestionRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level4ProblemGoalId = pgIdByCode.get(rec.problemGoalCode);
        const scenarioQuestionId = qIdByCode.get(rec.questionCode);
        if (!level4ProblemGoalId) throw new Error(`GoalQuestion "${rec.externalCode}" references unknown ProblemGoal "${rec.problemGoalCode}"`);
        if (!scenarioQuestionId) throw new Error(`GoalQuestion "${rec.externalCode}" references unknown Question "${rec.questionCode}"`);
        const data = {
          externalCode: rec.externalCode,
          level4ProblemGoalId,
          scenarioQuestionId,
          displayOrder: rec.displayOrder,
          isActive: rec.isActive,
        };
        const existing = await tx.level4GoalQuestion.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          await tx.level4GoalQuestion.create({ data });
          gqStats.created++;
        } else if (
          existing.level4ProblemGoalId === data.level4ProblemGoalId &&
          existing.scenarioQuestionId === data.scenarioQuestionId &&
          existing.displayOrder === data.displayOrder &&
          existing.isActive === data.isActive
        ) {
          gqStats.skipped++;
        } else {
          await tx.level4GoalQuestion.update({ where: { id: existing.id }, data });
          gqStats.updated++;
        }
      }
    }, TX_OPTIONS);
  }
  gqStats.dbTotal = await prisma.level4GoalQuestion.count();
  stats.push(gqStats);

  // 2.10 Resource
  const resIdByCode = new Map<string, string>();
  const resStats = newStats(
    "resources",
    "practical-tools.json + videos.json + action-plans.json + completion.json",
    resourceRecords.length,
  );
  for (const batch of chunk(resourceRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const existing = await tx.resource.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          const created = await tx.resource.create({ data: rec });
          resIdByCode.set(rec.externalCode, created.id);
          resStats.created++;
        } else {
          resIdByCode.set(rec.externalCode, existing.id);
          if (
            existing.title === rec.title &&
            existing.description === rec.description &&
            existing.resourceTypeId === rec.resourceTypeId &&
            existing.status === rec.status
          ) {
            resStats.skipped++;
          } else {
            await tx.resource.update({ where: { id: existing.id }, data: rec });
            resStats.updated++;
          }
        }
      }
    }, TX_OPTIONS);
  }
  resStats.dbTotal = await prisma.resource.count();
  stats.push(resStats);

  // 2.11 Tool
  const toolStats = newStats("tools", "practical-tools.json", toolRecords.length);
  for (const batch of chunk(toolRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const resourceId = resIdByCode.get(rec.resourceCode);
        if (!resourceId) throw new Error(`Tool "${rec.externalCode}" references unknown Resource "${rec.resourceCode}"`);
        const data = {
          externalCode: rec.externalCode,
          resourceId,
          instructions: rec.instructions,
          fileUrl: rec.fileUrl,
          expectedOutcome: rec.expectedOutcome,
        };
        const existing = await tx.tool.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          await tx.tool.create({ data });
          toolStats.created++;
        } else if (
          existing.resourceId === data.resourceId &&
          existing.instructions === data.instructions &&
          existing.fileUrl === data.fileUrl &&
          existing.expectedOutcome === data.expectedOutcome
        ) {
          toolStats.skipped++;
        } else {
          await tx.tool.update({ where: { id: existing.id }, data });
          toolStats.updated++;
        }
      }
    }, TX_OPTIONS);
  }
  toolStats.dbTotal = await prisma.tool.count();
  stats.push(toolStats);

  // 2.12 Video
  const videoStats = newStats("videos", "videos.json", videoRecords.length);
  for (const batch of chunk(videoRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const resourceId = resIdByCode.get(rec.resourceCode);
        const thumbnailResourceId = resIdByCode.get(rec.thumbnailResourceCode);
        if (!resourceId) throw new Error(`Video "${rec.externalCode}" references unknown Resource "${rec.resourceCode}"`);
        if (!thumbnailResourceId) throw new Error(`Video "${rec.externalCode}" references unknown Thumbnail Resource "${rec.thumbnailResourceCode}"`);
        const data = {
          externalCode: rec.externalCode,
          resourceId,
          videoUrl: rec.videoUrl,
          duration: rec.duration,
          thumbnailResourceId,
          thumbnailExternalCode: rec.thumbnailExternalCode,
          thumbnailUrl: rec.thumbnailUrl,
        };
        const existing = await tx.video.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          await tx.video.create({ data });
          videoStats.created++;
        } else if (
          existing.resourceId === data.resourceId &&
          existing.videoUrl === data.videoUrl &&
          existing.duration === data.duration &&
          existing.thumbnailResourceId === data.thumbnailResourceId &&
          existing.thumbnailExternalCode === data.thumbnailExternalCode &&
          existing.thumbnailUrl === data.thumbnailUrl
        ) {
          videoStats.skipped++;
        } else {
          await tx.video.update({ where: { id: existing.id }, data });
          videoStats.updated++;
        }
      }
    }, TX_OPTIONS);
  }
  videoStats.dbTotal = await prisma.video.count();
  stats.push(videoStats);

  // 2.13 Level4GoalResource
  const grStats = newStats(
    "level_4_goal_resources",
    "practical-tools.json + videos.json",
    goalResourceRecords.length,
  );
  for (const batch of chunk(goalResourceRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level4ProblemGoalId = pgIdByCode.get(rec.problemGoalCode);
        const resourceId = resIdByCode.get(rec.resourceCode);
        if (!level4ProblemGoalId) throw new Error(`GoalResource "${rec.externalCode}" references unknown ProblemGoal "${rec.problemGoalCode}"`);
        if (!resourceId) throw new Error(`GoalResource "${rec.externalCode}" references unknown Resource "${rec.resourceCode}"`);
        const data = {
          externalCode: rec.externalCode,
          level4ProblemGoalId,
          resourceId,
          displayOrder: rec.displayOrder,
          isActive: rec.isActive,
        };
        const existing = await tx.level4GoalResource.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          await tx.level4GoalResource.create({ data });
          grStats.created++;
        } else if (
          existing.level4ProblemGoalId === data.level4ProblemGoalId &&
          existing.resourceId === data.resourceId &&
          existing.displayOrder === data.displayOrder &&
          existing.isActive === data.isActive
        ) {
          grStats.skipped++;
        } else {
          await tx.level4GoalResource.update({ where: { id: existing.id }, data });
          grStats.updated++;
        }
      }
    }, TX_OPTIONS);
  }
  grStats.dbTotal = await prisma.level4GoalResource.count();
  stats.push(grStats);

  // 2.14 ActionPlanTemplate
  const apStats = newStats(
    "action_plan_templates",
    "action-plans.json + completion.json",
    actionPlanRecords.length,
  );
  for (const batch of chunk(actionPlanRecords, batchSize)) {
    await prisma.$transaction(async (tx) => {
      for (const rec of batch) {
        const level4ProblemGoalId = pgIdByCode.get(rec.problemGoalCode);
        if (!level4ProblemGoalId) throw new Error(`ActionPlan "${rec.externalCode}" references unknown ProblemGoal "${rec.problemGoalCode}"`);
        const resolveOptionalImg = (code: string | null) => {
          if (!code) return null;
          const id = resIdByCode.get(code);
          if (!id) throw new Error(`ActionPlan "${rec.externalCode}" references unknown Image Resource "${code}"`);
          return id;
        };
        const data = {
          externalCode: rec.externalCode,
          level4ProblemGoalId,
          suggestedAction: rec.suggestedAction,
          suggestedTimeframeText: rec.suggestedTimeframeText,
          achievementValidationExample: rec.achievementValidationExample,
          beforeActionImageResourceId: resolveOptionalImg(rec.beforeCode),
          afterActionImageResourceId: resolveOptionalImg(rec.afterCode),
          motivationalMessage: rec.motivationalMessage,
          reviewImageResourceId: resolveOptionalImg(rec.reviewCode),
          taskReminderImageResourceId: resolveOptionalImg(rec.taskReminderCode),
          customOnscreenMessage: rec.customOnscreenMessage,
          taskSavedWithoutReminderMessage: rec.taskSavedWithoutReminderMessage,
          taskSavedWithReminderMessage: rec.taskSavedWithReminderMessage,
        };
        const existing = await tx.actionPlanTemplate.findUnique({ where: { externalCode: rec.externalCode } });
        if (!existing) {
          await tx.actionPlanTemplate.create({ data });
          apStats.created++;
        } else if (
          existing.level4ProblemGoalId === data.level4ProblemGoalId &&
          existing.suggestedAction === data.suggestedAction &&
          existing.suggestedTimeframeText === data.suggestedTimeframeText &&
          existing.achievementValidationExample === data.achievementValidationExample &&
          existing.beforeActionImageResourceId === data.beforeActionImageResourceId &&
          existing.afterActionImageResourceId === data.afterActionImageResourceId &&
          existing.motivationalMessage === data.motivationalMessage &&
          existing.reviewImageResourceId === data.reviewImageResourceId &&
          existing.taskReminderImageResourceId === data.taskReminderImageResourceId &&
          existing.customOnscreenMessage === data.customOnscreenMessage &&
          existing.taskSavedWithoutReminderMessage === data.taskSavedWithoutReminderMessage &&
          existing.taskSavedWithReminderMessage === data.taskSavedWithReminderMessage
        ) {
          apStats.skipped++;
        } else {
          await tx.actionPlanTemplate.update({ where: { id: existing.id }, data });
          apStats.updated++;
        }
      }
    }, TX_OPTIONS);
  }
  apStats.dbTotal = await prisma.actionPlanTemplate.count();
  stats.push(apStats);

  return { workbookDir, filesDiscovered, tables: stats };
}

async function main(): Promise<void> {
  if (!process.env.CONTENT_DATABASE_URL) {
    throw new Error(
      "CONTENT_DATABASE_URL is required to run the seed script. Set it in your environment before running.",
    );
  }
  const prisma = new PrismaClient();
  try {
    const report = await seedWorkbookData(prisma);
    console.log(JSON.stringify(report, null, 2));
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  main().catch((err) => {
    console.error("[seed] Failed:", err);
    process.exit(1);
  });
}
