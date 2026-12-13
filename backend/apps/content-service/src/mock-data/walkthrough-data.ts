import problemMasterSource from "./workbook/problem-master.json";
import goalsSource from "./workbook/goals.json";
import questionsSource from "./workbook/scenario-questions.json";
import toolsSource from "./workbook/practical-tools.json";
import videosSource from "./workbook/videos.json";
import actionPlansSource from "./workbook/action-plans.json";
import completionSource from "./workbook/completion.json";
import type {
  ActionPlanRecord,
  GoalRecord,
  LifeAreaRecord,
  NeedDimensionRecord,
  ProblemAreaRecord,
  ProblemGoalQuestionRecord,
  ProblemGoalRecord,
  ProblemGoalResourceRecord,
  ProblemRecord,
  ResourceRecord,
  ScenarioQuestionRecord,
  ScenarioOptionRecord,
} from "./walkthrough.types";

type WorkbookValue = string | number | boolean | null;
type WorkbookRow = Record<string, WorkbookValue>;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function workbookRows(value: unknown, sheet: string): WorkbookRow[] {
  if (!Array.isArray(value)) {
    throw new Error(`Workbook sheet ${sheet} must contain a row array`);
  }
  return value.map((entry, index) => {
    if (!isRecord(entry)) {
      throw new Error(`Workbook sheet ${sheet}, row ${index + 1} is not an object`);
    }
    for (const cell of Object.values(entry)) {
      if (
        cell !== null &&
        typeof cell !== "string" &&
        typeof cell !== "number" &&
        typeof cell !== "boolean"
      ) {
        throw new Error(`Workbook sheet ${sheet}, row ${index + 1} has an unsupported cell`);
      }
    }
    return entry as WorkbookRow;
  });
}

function requiredText(row: WorkbookRow, key: string, context: string): string {
  const value = row[key];
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new Error(`${context}: required workbook value "${key}" is missing`);
  }
  return value;
}

function optionalText(row: WorkbookRow, key: string): string | null {
  const value = row[key];
  if (value === null || value === undefined || value === "") return null;
  if (typeof value !== "string") {
    throw new Error(`Workbook value "${key}" must be text`);
  }
  return value;
}

function numberValue(row: WorkbookRow, key: string, context: string): number {
  const value = row[key];
  if (
    value === null ||
    value === undefined ||
    (typeof value === "string" && value.trim().length === 0) ||
    (typeof value !== "string" && typeof value !== "number")
  ) {
    throw new Error(`${context}: workbook value "${key}" must be an integer`);
  }
  const parsed = typeof value === "number" ? value : Number(value);
  if (!Number.isInteger(parsed)) {
    throw new Error(`${context}: workbook value "${key}" must be an integer`);
  }
  return parsed;
}

function booleanValue(row: WorkbookRow, key: string, context: string): boolean {
  const value = row[key];
  if (typeof value === "boolean") return value;
  if (value === "1" || value === 1) return true;
  if (value === "0" || value === 0) return false;
  throw new Error(`${context}: workbook value "${key}" must be 0 or 1`);
}

function uniqueBy<T>(values: T[], keyOf: (value: T) => string, label: string): T[] {
  const seen = new Map<string, T>();
  return values.filter((value) => {
    const key = keyOf(value);
    const previous = seen.get(key);
    if (previous) {
      if (JSON.stringify(previous) !== JSON.stringify(value)) {
        throw new Error(`${label} ${key} has conflicting workbook values`);
      }
      return false;
    }
    seen.set(key, value);
    return true;
  });
}

function sortByOrder<T extends { displayOrder: number; id: string }>(values: T[]): T[] {
  return [...values].sort((a, b) => a.displayOrder - b.displayOrder || a.id.localeCompare(b.id));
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

const problemRows = workbookRows(problemMasterSource, "Problem Master");
const goalRows = workbookRows(goalsSource, "Goals");
const questionRows = workbookRows(questionsSource, "Scenario Questions");
const toolRows = workbookRows(toolsSource, "Practical Tools");
const videoRows = workbookRows(videosSource, "Videos");
const actionPlanRows = workbookRows(actionPlansSource, "Action Plans");
const completionRows = workbookRows(completionSource, "Completion");
const lifeAreaOrders = firstOccurrenceOrders(
  problemRows,
  (row) => requiredText(row, "Level 1 ID", "Problem Master"),
);
const needDimensionOrders = firstOccurrenceOrders(
  problemRows,
  (row) => requiredText(row, "Level 2 ID", "Problem Master"),
);
const problemAreaOrders = firstOccurrenceOrders(
  problemRows,
  (row) => requiredText(row, "Level 3 ID", "Problem Master"),
);

export const lifeAreas: LifeAreaRecord[] = uniqueBy(
  problemRows.map((row, index) => {
    const id = requiredText(row, "Level 1 ID", "Problem Master");
    return {
      id,
      name: requiredText(row, "Level 1 · Life Area", id),
      description: null,
      displayOrder: lifeAreaOrders[index],
      isActive: true,
    };
  }),
  (record) => record.id,
  "life area",
);

export const needDimensions: NeedDimensionRecord[] = uniqueBy(
  problemRows.map((row, index) => {
    const id = requiredText(row, "Level 2 ID", "Problem Master");
    return {
      id,
      lifeAreaId: requiredText(row, "Level 1 ID", id),
      name: requiredText(row, "Level 2 · Need Dimension", id),
      description: null,
      displayOrder: needDimensionOrders[index],
      isActive: true,
    };
  }),
  (record) => record.id,
  "need dimension",
);

export const problemAreas: ProblemAreaRecord[] = uniqueBy(
  problemRows.map((row, index) => {
    const id = requiredText(row, "Level 3 ID", "Problem Master");
    return {
      id,
      needDimensionId: requiredText(row, "Level 2 ID", id),
      name: requiredText(row, "Level 3 · Problem Area", id),
      description: null,
      displayOrder: problemAreaOrders[index],
      isActive: true,
    };
  }),
  (record) => record.id,
  "problem area",
);

export const problems: ProblemRecord[] = problemRows.map((row) => {
  const id = requiredText(row, "Level 4 Problem ID", "Problem Master");
  return {
    id,
    problemAreaId: requiredText(row, "Level 3 ID", id),
    title: requiredText(row, "Level 4 - Problem Title", id),
    problemStatement: requiredText(row, "Level 4 - Problem Statement", id),
    introduction: optionalText(row, "Introduction"),
    keyTakeaway: optionalText(row, "Key Takeaway"),
    illustrationResourceCode: optionalText(row, "Illustration Reference"),
    goalSelectionRequired: booleanValue(row, "Goal Selection Required?", id),
    displayOrder: numberValue(row, "Display Order", id),
    isActive: booleanValue(row, "Is Active", id),
  };
});

export const goals: GoalRecord[] = uniqueBy(
  goalRows.map((row) => {
    const id = requiredText(row, "Goal ID", "Goals");
    return {
      id,
      goalStatement: requiredText(row, "Goal Option", id),
      goalFocus: requiredText(row, "Goal Focus", id),
      sourceLevel3Code: requiredText(row, "Level 3 ID", id),
    };
  }),
  (record) => record.id,
  "goal",
);

export const problemGoals: ProblemGoalRecord[] = goalRows.map((row) => {
  const id = requiredText(row, "Level 4–Goal ID", "Goals");
  return {
    id,
    problemId: requiredText(row, "Problem ID", id),
    goalId: requiredText(row, "Goal ID", id),
    goalSlot: numberValue(row, "Goal Slot", id),
    isDefault: booleanValue(row, "Default Goal", id),
    isActive: booleanValue(row, "Goal Is Active", id),
  };
});

const questionById = new Map<string, ScenarioQuestionRecord>();
const problemGoalQuestions: ProblemGoalQuestionRecord[] = questionRows.map((row) => {
  const mappingId = requiredText(row, "Question Mapping ID", "Scenario Questions");
  const questionId = requiredText(row, "Question ID", mappingId);
  const optionKeys = ["A", "B", "C", "D"] as const;
  const options: ScenarioOptionRecord[] = optionKeys.map((key) => ({
    id: `${questionId}:${key}`,
    key,
    text: requiredText(row, `Option ${key}`, questionId),
  }));
  const record: ScenarioQuestionRecord = {
    id: questionId,
    questionText: requiredText(row, "Question", questionId),
    bestOptionKey: requiredText(row, "Best Answer", questionId),
    rightAnswerMessage: optionalText(row, "Right Answer Message"),
    wrongAnswerMessage: optionalText(row, "Wrong Answer Message"),
    keyTakeaway: optionalText(row, "Key Takeaway"),
    fixedOptionOrder: booleanValue(row, "Fixed Option Order", questionId),
    isActive: booleanValue(row, "Question Is Active", questionId),
    options,
  };
  const previous = questionById.get(questionId);
  if (previous && JSON.stringify(previous) !== JSON.stringify(record)) {
    throw new Error(`Question ${questionId} has conflicting workbook content`);
  }
  questionById.set(questionId, record);
  return {
    id: mappingId,
    problemGoalId: requiredText(row, "Level 4–Goal ID", mappingId),
    questionId,
    displayOrder: numberValue(row, "Display Order", mappingId),
    isActive: booleanValue(row, "Mapping Is Active", mappingId),
  };
});

export const scenarioQuestions = [...questionById.values()];
export const goalQuestions = problemGoalQuestions;

const resourcesById = new Map<string, ResourceRecord>();
const problemGoalResources: ProblemGoalResourceRecord[] = [];

function saveResource(resource: ResourceRecord): void {
  const previous = resourcesById.get(resource.id);
  if (previous && JSON.stringify(previous) !== JSON.stringify(resource)) {
    throw new Error(`Resource ${resource.id} has conflicting workbook content`);
  }
  resourcesById.set(resource.id, resource);
}

for (const row of toolRows) {
  const toolId = requiredText(row, "Tool ID", "Practical Tools");
  const resourceId = requiredText(row, "Resource ID", toolId);
  saveResource({
    id: resourceId,
    title: requiredText(row, "Tool Name", toolId),
    description: optionalText(row, "Description"),
    typeId: numberValue(row, "Resource Type ID", toolId),
    type: "TOOL",
    isActive: booleanValue(row, "Resource Is Active", toolId),
    tool: {
      id: toolId,
      instructions: optionalText(row, "Instructions"),
      fileUrl: optionalText(row, "File / URL"),
      expectedOutcome: optionalText(row, "Expected Outcome"),
    },
  });
  problemGoalResources.push({
    id: requiredText(row, "Resource Mapping ID", "Practical Tools"),
    problemGoalId: requiredText(row, "Level 4–Goal ID", toolId),
    resourceId,
    displayOrder: numberValue(row, "Display Order", toolId),
    isActive: booleanValue(row, "Mapping Is Active", toolId),
  });
}

for (const row of videoRows) {
  const videoId = requiredText(row, "Video ID", "Videos");
  const resourceId = requiredText(row, "Resource ID", videoId);
  const thumbnailId = requiredText(row, "Thumbnail ID", videoId);
  const thumbnailResourceId = requiredText(row, "Thumbnail Resource ID", videoId);
  const thumbnail = {
    id: thumbnailId,
    resourceId: thumbnailResourceId,
    title: requiredText(row, "Thumbnail Title", videoId),
    description: optionalText(row, "Thumbnail Description"),
    url: optionalText(row, "Thumbnail URL"),
  };
  saveResource({
    id: resourceId,
    title: requiredText(row, "Video Title", videoId),
    description: optionalText(row, "Description"),
    typeId: numberValue(row, "Resource Type ID", videoId),
    type: "VIDEO",
    isActive: booleanValue(row, "Video Resource Is Active", videoId),
    video: {
      id: videoId,
      url: optionalText(row, "Video URL"),
      duration: null,
      thumbnail,
    },
  });
  saveResource({
    id: thumbnailResourceId,
    title: thumbnail.title,
    description: thumbnail.description,
    typeId: numberValue(row, "Thumbnail Resource Type ID", videoId),
    type: "THUMBNAIL",
    isActive: booleanValue(row, "Thumbnail Resource Is Active", videoId),
  });
  problemGoalResources.push({
    id: requiredText(row, "Resource Mapping ID", videoId),
    problemGoalId: requiredText(row, "Level 4–Goal ID", videoId),
    resourceId,
    displayOrder: numberValue(row, "Display Order", videoId),
    isActive: booleanValue(row, "Mapping Is Active", videoId),
  });
}

export const resources = [...resourcesById.values()];
export const goalResources = problemGoalResources;

const completionByTemplateId = new Map<string, WorkbookRow>(
  completionRows.map((row): [string, WorkbookRow] => [
    requiredText(row, "Action Plan Template ID", "Completion"),
    row,
  ]),
);

export const actionPlans: ActionPlanRecord[] = actionPlanRows.map((row) => {
  const id = requiredText(row, "Action Plan Template ID", "Action Plans");
  const completion = completionByTemplateId.get(id);
  if (!completion) {
    throw new Error(`Action plan ${id} is missing its Completion sheet record`);
  }
  if (requiredText(completion, "Level 4–Goal ID", id) !== requiredText(row, "Level 4–Goal ID", id)) {
    throw new Error(`Action plan ${id} has a mismatched Level 4–Goal ID`);
  }
  return {
    id,
    problemGoalId: requiredText(row, "Level 4–Goal ID", id),
    suggestedAction: requiredText(row, "Suggested Action", id),
    suggestedTimeframeText: optionalText(row, "Suggested Timeframe Text"),
    achievementValidationExample: optionalText(row, "Achievement Validation Example"),
    beforeActionImageResourceId: optionalText(row, "Before Action Is Set Image Resource ID"),
    afterActionImageResourceId: optionalText(row, "After Action Is Set Image Resource ID"),
    motivationalMessage: optionalText(row, "Motivational Message"),
    reviewImageResourceId: optionalText(row, "Action Plan Review Image Resource ID"),
    taskReminderImageResourceId: optionalText(completion, "Task and Reminder Image Resource ID"),
    customOnscreenMessage: optionalText(completion, "Custom Onscreen Message"),
    taskSavedWithoutReminderMessage: optionalText(completion, "Task Saved Without Reminder Message"),
    taskSavedWithReminderMessage: optionalText(completion, "Task Saved With Reminder Message"),
  };
});

export const activeLifeAreas = sortByOrder(lifeAreas.filter((record) => record.isActive));
export const activeNeedDimensions = sortByOrder(needDimensions.filter((record) => record.isActive));
export const activeProblemAreas = sortByOrder(problemAreas.filter((record) => record.isActive));
export const activeProblems = sortByOrder(problems.filter((record) => record.isActive));
export const activeProblemGoals = problemGoals.filter((record) => record.isActive);
export const activeQuestions = scenarioQuestions.filter((record) => record.isActive);
export const activeGoalQuestions = goalQuestions.filter((record) => record.isActive);
export const activeResources = resources.filter((record) => record.isActive);
export const activeGoalResources = goalResources.filter((record) => record.isActive);
