# Database Ownership Matrix (Draft)

This matrix incorporates the supplied level-wise DBML. The Prisma schemas
remain drafts; do not generate or run migrations until the models and
workbook-to-database mappings are reviewed.

| Database | Owner | Tables (draft) | Notes |
| --- | --- | --- | --- |
| identity_db | identity-service | users, refresh_tokens, guest_sessions, user_profiles | auth + guest conversion |
| content_db | content-service | topics, questions, level_1_life_areas through level_4_problems, goals, scenario_questions, resources, resource children, action_plan_templates | walkthrough content; answer keys stay server-side |
| assessment_db | assessment-service | assessments, assessment_questions, assessment_options, assessment_attempts, assessment_responses | server-side scoring only |
| progress_db | progress-service | user_video_progress, user_topic_progress, user_activity_logs, user_daily_stats, user_walkthroughs, user_question_attempts, user_action_plans, user_walkthrough_stage_progress | user-specific walkthrough state; content and identity IDs are scalar references |
| — | api-gateway | none | routes, does not own data |

Shared conventions (draft):

- UUID primary keys, `createdAt`/`updatedAt` timestamps.
- Indexes on hot lookup paths (user + date/topic, published + order).
- Unique constraints: user email, refresh token hash, (user, video),
  (user, topic), (user, date), (user, assessment, startedAt).
- Foreign keys only within a service.
- Every domain DB hosts a `OutboxEvent` table (transactional outbox).

Status: **DRAFT — do not run `prisma migrate` until the data model is
reviewed and approved.** See [workbook-mapping.md](./workbook-mapping.md)
for workbook coverage and unresolved asset references.
