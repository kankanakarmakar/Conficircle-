export interface ApiEnvelope<T> {
  success: true;
  data: T;
  meta?: { total: number };
}

export interface LifeAreaRecord {
  id: string;
  name: string;
  description: string | null;
  displayOrder: number;
  isActive: boolean;
}

export interface NeedDimensionRecord extends LifeAreaRecord {
  lifeAreaId: string;
}

export interface ProblemAreaRecord extends LifeAreaRecord {
  needDimensionId: string;
}

export interface ProblemRecord {
  id: string;
  problemAreaId: string;
  title: string;
  problemStatement: string;
  introduction: string | null;
  keyTakeaway: string | null;
  illustrationResourceCode: string | null;
  goalSelectionRequired: boolean;
  displayOrder: number;
  isActive: boolean;
}

export interface GoalRecord {
  id: string;
  goalStatement: string;
  goalFocus: string;
  sourceLevel3Code: string;
}

export interface ProblemGoalRecord {
  id: string;
  problemId: string;
  goalId: string;
  goalSlot: number;
  isDefault: boolean;
  isActive: boolean;
}

export interface ScenarioOptionRecord {
  id: string;
  key: string;
  text: string;
}

export interface ScenarioQuestionRecord {
  id: string;
  questionText: string;
  bestOptionKey: string;
  rightAnswerMessage: string | null;
  wrongAnswerMessage: string | null;
  keyTakeaway: string | null;
  fixedOptionOrder: boolean;
  isActive: boolean;
  options: ScenarioOptionRecord[];
}

export interface ProblemGoalQuestionRecord {
  id: string;
  problemGoalId: string;
  questionId: string;
  displayOrder: number;
  isActive: boolean;
}

export interface VideoDetails {
  id: string;
  url: string | null;
  duration: number | null;
  thumbnail: {
    id: string;
    resourceId: string;
    title: string;
    description: string | null;
    url: string | null;
  };
}

export interface ToolDetails {
  id: string;
  instructions: string | null;
  fileUrl: string | null;
  expectedOutcome: string | null;
}

export interface ResourceRecord {
  id: string;
  title: string;
  description: string | null;
  typeId: number;
  type: string;
  isActive: boolean;
  video?: VideoDetails;
  tool?: ToolDetails;
}

export interface ProblemGoalResourceRecord {
  id: string;
  problemGoalId: string;
  resourceId: string;
  displayOrder: number;
  isActive: boolean;
}

export interface ActionPlanRecord {
  id: string;
  problemGoalId: string;
  suggestedAction: string;
  suggestedTimeframeText: string | null;
  achievementValidationExample: string | null;
  beforeActionImageResourceId: string | null;
  afterActionImageResourceId: string | null;
  motivationalMessage: string | null;
  reviewImageResourceId: string | null;
  taskReminderImageResourceId: string | null;
  customOnscreenMessage: string | null;
  taskSavedWithoutReminderMessage: string | null;
  taskSavedWithReminderMessage: string | null;
}

export interface PublicQuestionRecord {
  id: string;
  questionText: string;
  displayOrder?: number;
  options: ScenarioOptionRecord[];
}
