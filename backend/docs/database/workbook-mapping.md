# Walkthrough Workbook Mapping and Validation

The mock provider reads JSON exports of the supplied workbook from
`apps/content-service/src/mock-data/workbook/`. The exports preserve source
columns, including developer-reference and asset-status fields. Typed mapping
is in `apps/content-service/src/mock-data/walkthrough-data.ts`; raw export
data is never rewritten by the provider.

## Sheet coverage

| Workbook sheet | Rows | Export | Content model / mapping |
| --- | ---: | --- | --- |
| Problem Master | 4 | `problem-master.json` | `Level1LifeArea`, `Level2NeedDimension`, `Level3ProblemArea`, `Level4Problem` |
| Goals | 8 | `goals.json` | `Goal`, `Level4ProblemGoal` |
| Scenario Questions | 24 | `scenario-questions.json` | `ScenarioQuestion`, four `ScenarioQuestionOption` records per question, `Level4GoalQuestion` |
| Practical Tools | 16 | `practical-tools.json` | `Resource`, `Tool`, `Level4GoalResource` |
| Videos | 16 | `videos.json` | `Resource`, `Video`, thumbnail `Resource`, `Level4GoalResource` |
| Action Plans | 8 | `action-plans.json` | `ActionPlanTemplate` |
| Completion | 8 | `completion.json` | Completion copy joined to its action-plan template for the mock API |

Workbook identifiers are returned as stable mock IDs (for example `P002`,
`P002-G01`, and `L4G-P002-01`); they are not generated database UUIDs.
Repeated resource IDs are de-duplicated as content records while retaining
the distinct goal-resource mapping rows.

## Validation and decisions

- All seven sheets have the row counts above and their required mapped cells
  are populated. Numeric display-order values are parsed to integers and
  workbook booleans are parsed as booleans.
- The workbook does not supply independent display orders for Levels 1–3.
  Their mock display order follows first appearance in Problem Master.
- Levels 1–3 have no separate sheets or active-state columns; the mock
  hierarchy is derived from Problem Master and marked active.
- `Level 3 ID` on the Goals sheet is source context, not a column on the
  DBML `Goal` table. The mock goal DTO keeps it as `sourceLevel3Code`;
  database seeding should not add it to `goals` without a schema decision.
- Problem Master also carries image briefs/status, a goal-selection prompt,
  and progress-dot guidance; these are preserved in raw JSON but have no
  corresponding DBML columns and are not part of the current API DTO.
- The database uses UUID primary/foreign keys while the workbook uses
  external codes. Seeding must resolve each parent/mapping code to its
  database UUID; the mock API deliberately returns the workbook codes.
- Resource type IDs are preserved (`1=VIDEO`, `2=TOOL`, `10=THUMBNAIL`).
  The workbook has no complete type-9 image resources even though the DBML
  defines that resource type.
- Public question DTOs omit `bestOptionKey`, `rightAnswerMessage`,
  `wrongAnswerMessage`, and `keyTakeaway`; these remain server-side.
- Scenario option IDs are deterministic mock keys (`<question-code>:A` etc.);
  the database option rows need generated UUIDs when seeded.
- Video URLs and practical-tool file URLs are blank in the workbook and are
  returned as `null`. No substitute media URLs are added.
- Illustration and action-plan image references are provisional codes
  (including `IMG-*`) without complete resource rows. They remain source
  references in mock records, not fabricated resources. Before DB seeding,
  create approved resource rows and map these codes to database UUIDs; the
  DBML image columns are UUID references.
- Shared Tool and Video IDs remain separate mapping records for each goal,
  but resolve to one canonical resource/video record.
- Completion messages are joined by `Action Plan Template ID`; mismatched
  goal IDs or missing completion rows fail validation. The completion
  sheet's developer-reference condition is retained only in raw JSON and
  does not implement a completion workflow.

Content taxonomy and templates are owned by content-service. The
`UserWalkthrough`, question attempts, user action plans, and stage-progress
models are in progress-service, with content and identity identifiers kept
as scalar references across service databases. These Prisma models are
draft-only; no migrations or database seeding were run.
