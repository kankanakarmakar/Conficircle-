-- CreateEnum
CREATE TYPE "DifficultyLevel" AS ENUM ('beginner', 'intermediate', 'advanced');

-- CreateTable
CREATE TABLE "Topic" (
    "id" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "difficultyLevel" "DifficultyLevel" NOT NULL DEFAULT 'beginner',
    "orderIndex" INTEGER NOT NULL,
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Topic_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Question" (
    "id" UUID NOT NULL,
    "topicId" UUID NOT NULL,
    "prompt" TEXT NOT NULL,
    "difficultyLevel" "DifficultyLevel" NOT NULL DEFAULT 'beginner',
    "orderIndex" INTEGER NOT NULL,
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Question_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "QuestionOption" (
    "id" UUID NOT NULL,
    "questionId" UUID NOT NULL,
    "text" TEXT NOT NULL,
    "orderIndex" INTEGER NOT NULL,
    "isCorrect" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "QuestionOption_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "QuickTip" (
    "id" UUID NOT NULL,
    "topicId" UUID,
    "content" TEXT NOT NULL,
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "QuickTip_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "VideoResource" (
    "id" UUID NOT NULL,
    "topicId" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "url" TEXT NOT NULL,
    "durationSeconds" INTEGER,
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "VideoResource_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LearningResource" (
    "id" UUID NOT NULL,
    "topicId" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "url" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LearningResource_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ContentPublication" (
    "id" UUID NOT NULL,
    "topicId" UUID NOT NULL,
    "status" TEXT NOT NULL,
    "publishedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ContentPublication_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "OutboxEvent" (
    "id" UUID NOT NULL,
    "eventType" TEXT NOT NULL,
    "routingKey" TEXT NOT NULL,
    "payload" JSONB NOT NULL,
    "processedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "OutboxEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_1_life_areas" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(30) NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "description" TEXT,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_1_life_areas_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_2_need_dimensions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(30) NOT NULL,
    "level_1_id" UUID NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "description" TEXT,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_2_need_dimensions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_3_problem_areas" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(30) NOT NULL,
    "level_2_id" UUID NOT NULL,
    "name" VARCHAR(200) NOT NULL,
    "description" TEXT,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_3_problem_areas_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_4_problems" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(30) NOT NULL,
    "level_3_id" UUID NOT NULL,
    "title" VARCHAR(250) NOT NULL,
    "problem_statement" TEXT NOT NULL,
    "introduction" TEXT,
    "key_takeaway" TEXT,
    "illustration_resource_code" VARCHAR(50),
    "goal_selection_required" BOOLEAN NOT NULL DEFAULT false,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_4_problems_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "goals" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(30) NOT NULL,
    "goal_statement" TEXT NOT NULL,
    "goal_focus" VARCHAR(250) NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "goals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_4_problem_goals" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(40) NOT NULL,
    "level_4_problem_id" UUID NOT NULL,
    "goal_id" UUID NOT NULL,
    "goal_slot" INTEGER NOT NULL,
    "is_default" BOOLEAN NOT NULL DEFAULT false,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_4_problem_goals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "scenario_questions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(40) NOT NULL,
    "question_text" TEXT NOT NULL,
    "best_option_key" VARCHAR(1) NOT NULL,
    "right_answer_message" TEXT,
    "wrong_answer_message" TEXT,
    "key_takeaway" TEXT,
    "fixed_option_order" BOOLEAN NOT NULL DEFAULT false,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "scenario_questions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "scenario_question_options" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "scenario_question_id" UUID NOT NULL,
    "option_key" VARCHAR(1) NOT NULL,
    "option_text" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "scenario_question_options_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_4_goal_questions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(50) NOT NULL,
    "level_4_problem_goal_id" UUID NOT NULL,
    "scenario_question_id" UUID NOT NULL,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_4_goal_questions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "resource_types" (
    "id" SMALLINT NOT NULL,
    "code" VARCHAR(50) NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "resource_types_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "resources" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(50),
    "topic_id" UUID,
    "title" VARCHAR(200) NOT NULL,
    "description" TEXT,
    "resource_type_id" SMALLINT NOT NULL,
    "status" SMALLINT NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "resources_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "videos" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(40),
    "resource_id" UUID NOT NULL,
    "question_id" UUID,
    "video_url" VARCHAR(1000),
    "duration" INTEGER,
    "thumbnail_resource_id" UUID,
    "thumbnail_external_code" VARCHAR(40),
    "thumbnail_url" VARCHAR(1000),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "videos_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "tools" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(40),
    "resource_id" UUID NOT NULL,
    "instructions" TEXT,
    "file_url" VARCHAR(1000),
    "expected_outcome" TEXT,
    "tool_config" JSONB,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "tools_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "articles" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "article_url" VARCHAR(1000),
    "content" TEXT,
    "author" VARCHAR(200),
    "source" VARCHAR(300),
    "published_at" TIMESTAMPTZ(6),
    "reading_time" INTEGER,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "articles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "quotes" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "quote_text" TEXT NOT NULL,
    "author" VARCHAR(200),
    "source" VARCHAR(300),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "quotes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "stories" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "content" TEXT NOT NULL,
    "author" VARCHAR(200),
    "cover_image_url" VARCHAR(1000),
    "reading_time" INTEGER,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "stories_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "do_you_know" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "content" TEXT NOT NULL,
    "source" VARCHAR(300),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "do_you_know_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "practical_advice" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "content" TEXT NOT NULL,
    "author" VARCHAR(200),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "practical_advice_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "one_small_steps" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "resource_id" UUID NOT NULL,
    "step_text" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "one_small_steps_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "level_4_goal_resources" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(50),
    "level_4_problem_goal_id" UUID NOT NULL,
    "resource_id" UUID NOT NULL,
    "display_order" INTEGER NOT NULL DEFAULT 1,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "level_4_goal_resources_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "action_plan_templates" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "external_code" VARCHAR(40) NOT NULL,
    "level_4_problem_goal_id" UUID NOT NULL,
    "suggested_action" TEXT NOT NULL,
    "suggested_timeframe_text" TEXT,
    "achievement_validation_example" TEXT,
    "before_action_image_resource_id" UUID,
    "after_action_image_resource_id" UUID,
    "motivational_message" TEXT,
    "review_image_resource_id" UUID,
    "task_reminder_image_resource_id" UUID,
    "custom_onscreen_message" TEXT,
    "task_saved_without_reminder_message" VARCHAR(500),
    "task_saved_with_reminder_message" VARCHAR(500),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "action_plan_templates_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "Topic_isPublished_orderIndex_idx" ON "Topic"("isPublished", "orderIndex");

-- CreateIndex
CREATE INDEX "Topic_difficultyLevel_idx" ON "Topic"("difficultyLevel");

-- CreateIndex
CREATE INDEX "Question_topicId_orderIndex_idx" ON "Question"("topicId", "orderIndex");

-- CreateIndex
CREATE INDEX "Question_difficultyLevel_idx" ON "Question"("difficultyLevel");

-- CreateIndex
CREATE INDEX "QuestionOption_questionId_orderIndex_idx" ON "QuestionOption"("questionId", "orderIndex");

-- CreateIndex
CREATE INDEX "QuickTip_topicId_idx" ON "QuickTip"("topicId");

-- CreateIndex
CREATE INDEX "VideoResource_topicId_idx" ON "VideoResource"("topicId");

-- CreateIndex
CREATE INDEX "LearningResource_topicId_idx" ON "LearningResource"("topicId");

-- CreateIndex
CREATE INDEX "ContentPublication_topicId_status_idx" ON "ContentPublication"("topicId", "status");

-- CreateIndex
CREATE INDEX "OutboxEvent_processedAt_idx" ON "OutboxEvent"("processedAt");

-- CreateIndex
CREATE UNIQUE INDEX "level_1_life_areas_external_code_key" ON "level_1_life_areas"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "level_2_need_dimensions_external_code_key" ON "level_2_need_dimensions"("external_code");

-- CreateIndex
CREATE INDEX "level_2_need_dimensions_level_1_id_display_order_idx" ON "level_2_need_dimensions"("level_1_id", "display_order");

-- CreateIndex
CREATE UNIQUE INDEX "level_3_problem_areas_external_code_key" ON "level_3_problem_areas"("external_code");

-- CreateIndex
CREATE INDEX "level_3_problem_areas_level_2_id_display_order_idx" ON "level_3_problem_areas"("level_2_id", "display_order");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_problems_external_code_key" ON "level_4_problems"("external_code");

-- CreateIndex
CREATE INDEX "level_4_problems_level_3_id_display_order_idx" ON "level_4_problems"("level_3_id", "display_order");

-- CreateIndex
CREATE INDEX "level_4_problems_is_active_idx" ON "level_4_problems"("is_active");

-- CreateIndex
CREATE UNIQUE INDEX "goals_external_code_key" ON "goals"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_problem_goals_external_code_key" ON "level_4_problem_goals"("external_code");

-- CreateIndex
CREATE INDEX "level_4_problem_goals_goal_id_idx" ON "level_4_problem_goals"("goal_id");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_problem_goals_level_4_problem_id_goal_slot_key" ON "level_4_problem_goals"("level_4_problem_id", "goal_slot");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_problem_goals_level_4_problem_id_goal_id_key" ON "level_4_problem_goals"("level_4_problem_id", "goal_id");

-- CreateIndex
CREATE UNIQUE INDEX "scenario_questions_external_code_key" ON "scenario_questions"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "scenario_question_options_scenario_question_id_option_key_key" ON "scenario_question_options"("scenario_question_id", "option_key");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_goal_questions_external_code_key" ON "level_4_goal_questions"("external_code");

-- CreateIndex
CREATE INDEX "level_4_goal_questions_level_4_problem_goal_id_display_orde_idx" ON "level_4_goal_questions"("level_4_problem_goal_id", "display_order");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_goal_questions_level_4_problem_goal_id_scenario_que_key" ON "level_4_goal_questions"("level_4_problem_goal_id", "scenario_question_id");

-- CreateIndex
CREATE UNIQUE INDEX "resource_types_code_key" ON "resource_types"("code");

-- CreateIndex
CREATE UNIQUE INDEX "resources_external_code_key" ON "resources"("external_code");

-- CreateIndex
CREATE INDEX "resources_topic_id_idx" ON "resources"("topic_id");

-- CreateIndex
CREATE INDEX "resources_resource_type_id_idx" ON "resources"("resource_type_id");

-- CreateIndex
CREATE INDEX "resources_status_idx" ON "resources"("status");

-- CreateIndex
CREATE UNIQUE INDEX "videos_external_code_key" ON "videos"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "videos_resource_id_key" ON "videos"("resource_id");

-- CreateIndex
CREATE INDEX "videos_question_id_idx" ON "videos"("question_id");

-- CreateIndex
CREATE INDEX "videos_thumbnail_resource_id_idx" ON "videos"("thumbnail_resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "tools_external_code_key" ON "tools"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "tools_resource_id_key" ON "tools"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "articles_resource_id_key" ON "articles"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "quotes_resource_id_key" ON "quotes"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "stories_resource_id_key" ON "stories"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "do_you_know_resource_id_key" ON "do_you_know"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "practical_advice_resource_id_key" ON "practical_advice"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "one_small_steps_resource_id_key" ON "one_small_steps"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_goal_resources_external_code_key" ON "level_4_goal_resources"("external_code");

-- CreateIndex
CREATE INDEX "level_4_goal_resources_level_4_problem_goal_id_display_orde_idx" ON "level_4_goal_resources"("level_4_problem_goal_id", "display_order");

-- CreateIndex
CREATE INDEX "level_4_goal_resources_resource_id_idx" ON "level_4_goal_resources"("resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "level_4_goal_resources_level_4_problem_goal_id_resource_id_key" ON "level_4_goal_resources"("level_4_problem_goal_id", "resource_id");

-- CreateIndex
CREATE UNIQUE INDEX "action_plan_templates_external_code_key" ON "action_plan_templates"("external_code");

-- CreateIndex
CREATE UNIQUE INDEX "action_plan_templates_level_4_problem_goal_id_key" ON "action_plan_templates"("level_4_problem_goal_id");

-- AddForeignKey
ALTER TABLE "Question" ADD CONSTRAINT "Question_topicId_fkey" FOREIGN KEY ("topicId") REFERENCES "Topic"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "QuestionOption" ADD CONSTRAINT "QuestionOption_questionId_fkey" FOREIGN KEY ("questionId") REFERENCES "Question"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "QuickTip" ADD CONSTRAINT "QuickTip_topicId_fkey" FOREIGN KEY ("topicId") REFERENCES "Topic"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "VideoResource" ADD CONSTRAINT "VideoResource_topicId_fkey" FOREIGN KEY ("topicId") REFERENCES "Topic"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "LearningResource" ADD CONSTRAINT "LearningResource_topicId_fkey" FOREIGN KEY ("topicId") REFERENCES "Topic"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_2_need_dimensions" ADD CONSTRAINT "level_2_need_dimensions_level_1_id_fkey" FOREIGN KEY ("level_1_id") REFERENCES "level_1_life_areas"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_3_problem_areas" ADD CONSTRAINT "level_3_problem_areas_level_2_id_fkey" FOREIGN KEY ("level_2_id") REFERENCES "level_2_need_dimensions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_problems" ADD CONSTRAINT "level_4_problems_level_3_id_fkey" FOREIGN KEY ("level_3_id") REFERENCES "level_3_problem_areas"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_problem_goals" ADD CONSTRAINT "level_4_problem_goals_level_4_problem_id_fkey" FOREIGN KEY ("level_4_problem_id") REFERENCES "level_4_problems"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_problem_goals" ADD CONSTRAINT "level_4_problem_goals_goal_id_fkey" FOREIGN KEY ("goal_id") REFERENCES "goals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "scenario_question_options" ADD CONSTRAINT "scenario_question_options_scenario_question_id_fkey" FOREIGN KEY ("scenario_question_id") REFERENCES "scenario_questions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_goal_questions" ADD CONSTRAINT "level_4_goal_questions_level_4_problem_goal_id_fkey" FOREIGN KEY ("level_4_problem_goal_id") REFERENCES "level_4_problem_goals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_goal_questions" ADD CONSTRAINT "level_4_goal_questions_scenario_question_id_fkey" FOREIGN KEY ("scenario_question_id") REFERENCES "scenario_questions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "resources" ADD CONSTRAINT "resources_topic_id_fkey" FOREIGN KEY ("topic_id") REFERENCES "Topic"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "resources" ADD CONSTRAINT "resources_resource_type_id_fkey" FOREIGN KEY ("resource_type_id") REFERENCES "resource_types"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "videos" ADD CONSTRAINT "videos_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "videos" ADD CONSTRAINT "videos_question_id_fkey" FOREIGN KEY ("question_id") REFERENCES "Question"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "videos" ADD CONSTRAINT "videos_thumbnail_resource_id_fkey" FOREIGN KEY ("thumbnail_resource_id") REFERENCES "resources"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "tools" ADD CONSTRAINT "tools_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "articles" ADD CONSTRAINT "articles_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "quotes" ADD CONSTRAINT "quotes_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "stories" ADD CONSTRAINT "stories_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "do_you_know" ADD CONSTRAINT "do_you_know_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "practical_advice" ADD CONSTRAINT "practical_advice_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "one_small_steps" ADD CONSTRAINT "one_small_steps_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_goal_resources" ADD CONSTRAINT "level_4_goal_resources_level_4_problem_goal_id_fkey" FOREIGN KEY ("level_4_problem_goal_id") REFERENCES "level_4_problem_goals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "level_4_goal_resources" ADD CONSTRAINT "level_4_goal_resources_resource_id_fkey" FOREIGN KEY ("resource_id") REFERENCES "resources"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "action_plan_templates" ADD CONSTRAINT "action_plan_templates_level_4_problem_goal_id_fkey" FOREIGN KEY ("level_4_problem_goal_id") REFERENCES "level_4_problem_goals"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "action_plan_templates" ADD CONSTRAINT "action_plan_templates_before_action_image_resource_id_fkey" FOREIGN KEY ("before_action_image_resource_id") REFERENCES "resources"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "action_plan_templates" ADD CONSTRAINT "action_plan_templates_after_action_image_resource_id_fkey" FOREIGN KEY ("after_action_image_resource_id") REFERENCES "resources"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "action_plan_templates" ADD CONSTRAINT "action_plan_templates_review_image_resource_id_fkey" FOREIGN KEY ("review_image_resource_id") REFERENCES "resources"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "action_plan_templates" ADD CONSTRAINT "action_plan_templates_task_reminder_image_resource_id_fkey" FOREIGN KEY ("task_reminder_image_resource_id") REFERENCES "resources"("id") ON DELETE SET NULL ON UPDATE CASCADE;

