# 04 — Database Architecture, Migrations & Seeding Gaps

## Multi-Database Layout

Local development runs a single PostgreSQL 16.2 container hosting **four isolated logical databases** (created by `infrastructure/postgres/init/01-init-databases.sh`):

| Logical Database | Owning Service | Env Var | Migration Status | Model Summary |
| --- | --- | --- | --- | --- |
| **`content_db`** | `content-service` | `CONTENT_DATABASE_URL` | **Active migration** (`20261220000000_init`) + seeded & verified | **Walkthrough:** `Level1LifeArea`, `Level2NeedDimension`, `Level3ProblemArea`, `Level4Problem`, `Goal`, `Level4ProblemGoal`, `ScenarioQuestion`, `ScenarioQuestionOption`, `Level4GoalQuestion`, `ResourceType`, `Resource`, `Video`, `Tool`, `Article`, `Quote`, `Story`, `DoYouKnow`, `PracticalAdvice`, `OneSmallStep`, `Level4GoalResource`, `ActionPlanTemplate`.<br/>**Legacy draft (still present):** `Topic`, `Question`, `QuestionOption`, `QuickTip`, `VideoResource`, `LearningResource`, `ContentPublication`, `OutboxEvent`. |
| **`identity_db`** | `identity-service` | `IDENTITY_DATABASE_URL` | **Draft only — no migrations** | `User`, `RefreshSession`, `GuestSession`, `OutboxEvent`, enum `Role` (`user`, `admin`). Note: `ownership-matrix.md` lists `user_profiles`, which is **not yet** in `schema.prisma`. |
| **`assessment_db`** | `assessment-service` | `ASSESSMENT_DATABASE_URL` | **Draft only — no migrations** | `Assessment`, `AssessmentQuestion`, `AssessmentOption`, `AssessmentAttempt`, `AttemptResponse`, `OutboxEvent`, enum `DifficultyLevel`. |
| **`progress_db`** | `progress-service` | `PROGRESS_DATABASE_URL` | **Draft only — no migrations** | `VideoProgress`, `TopicProgress`, `ActivityEvent`, `DailyStat`, `UserWalkthrough`, `UserQuestionAttempt`, `UserActionPlan`, `UserWalkthroughStageProgress`, `OutboxEvent`. |

## Content Service Workbook Seeding & Verification (`apps/content-service/prisma/`)

`content-service` includes an idempotent **JSON-to-PostgreSQL** seeding pipeline (`prisma/seed.ts`) and integrity verifier (`prisma/verify.ts`) consuming the 7 JSON files in `apps/content-service/src/mock-data/workbook/`:

| Source JSON File | Rows | Target PostgreSQL Table(s) |
| --- | ---: | --- |
| `problem-master.json` | 4 | `level_1_life_areas`, `level_2_need_dimensions`, `level_3_problem_areas`, `level_4_problems` |
| `goals.json` | 8 | `goals`, `level_4_problem_goals` |
| `scenario-questions.json` | 24 | `scenario_questions`, `scenario_question_options` (96 rows), `level_4_goal_questions` |
| `practical-tools.json` | 16 | `resources`, `tools`, `level_4_goal_resources` |
| `videos.json` | 16 | `resources` (video + thumbnail), `videos`, `level_4_goal_resources` |
| `action-plans.json` | 8 | `action_plan_templates`, `resources` (`IMG-*` placeholders with `status=0`, `resourceTypeId=11`) |
| `completion.json` | 8 | Joined by `Action Plan Template ID` onto `action_plan_templates` |

**Seeder Behavior:**
- Validates all 7 JSON files and rejects unexpected `.json` files before touching the DB.
- Seeds in strict FK dependency order using batched transactions (`batchSize=20`, 60s timeout) and diff-based upserts (reporting `created`, `updated`, `skipped`, `failed`, `dbTotal`).
- Seeds `resource_types` with IDs: `1=VIDEO`, `2=TOOL`, `10=THUMBNAIL`, `11=IMAGE`.
- Resolves workbook external codes (e.g., `P002`, `L4G-P002-01`) to generated PostgreSQL UUIDs while preserving `external_code` for stable API lookups.

## Known Seeding, Reload & Schema Alignment Gaps

1. **Missing Source Artifacts in Workspace:** The upstream Excel workbook (`ConfiCircle_Database_Model.xlsx`), DBML schema files (`*.dbml`), and Python DML/import script (`generate_dml-v2.py`) are **not present in this repository**. Only the pre-exported JSON snapshots under `apps/content-service/src/mock-data/workbook/` exist in Git. Obtain those upstream files from the outgoing owner before attempting full workbook-to-SQL reloads.
2. **Resource Type ID Drift (`IMAGE`):** `docs/database/workbook-mapping.md` states the DBML defines image resources as type `9`, whereas `prisma/seed.ts` seeds `IMAGE` as `resource_type_id = 11`. Confirm the canonical ID against the authoritative DBML before production reloads.
3. **Provisional `IMG-*` Placeholders & `null` Media URLs:** Video URLs, thumbnail URLs, and practical-tool file URLs are `null`. Action-plan image codes (`IMG-P002-AP01-BEFORE`, etc.) are seeded as `status=0` placeholder rows in `resources` so FK constraints pass without exposing incomplete assets on `GET /resources`.
4. **Legacy + Walkthrough Model Coexistence in `content_db`:** `apps/content-service/prisma/schema.prisma` contains both legacy draft tables (`Topic`, `Question`, `QuickTip`, `VideoResource`, `LearningResource`, `ContentPublication`) and the Level 1-4 walkthrough tables; `20261220000000_init` migrated **all** of them. Decide whether legacy tables should be removed or wired to `/topics` and `/quicktips`.
5. **Unmigrated Services:** `identity_db`, `assessment_db`, and `progress_db` have **no migrations** and remain marked `DRAFT` (see `docs/decisions/0001-sourcing-models.md`).