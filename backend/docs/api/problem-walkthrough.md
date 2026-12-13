# Problem Walkthrough API (Mock Data)

The content service serves the supplied master-data workbook as a read-only
walkthrough API. Requests should go through the API Gateway using the
`/api/v1` prefix. Gateway GET requests for these content routes support
optional authentication; a supplied token must still be valid.

## Endpoints

| Method and path | Purpose |
| --- | --- |
| `GET /life-areas` | List active Level 1 life areas |
| `GET /life-areas/:lifeAreaId` | Get a life area |
| `GET /life-areas/:lifeAreaId/need-dimensions` | List its Level 2 dimensions |
| `GET /need-dimensions/:needDimensionId` | Get a need dimension |
| `GET /need-dimensions/:needDimensionId/problem-areas` | List its Level 3 problem areas |
| `GET /problem-areas/:problemAreaId` | Get a problem area |
| `GET /problem-areas/:problemAreaId/problems` | List its active Level 4 problems |
| `GET /problems/:problemId` | Get problem content |
| `GET /problems/:problemId/goals` | List active goals in goal-slot order |
| `GET /goals/:goalId` | Get goal content |
| `GET /problem-goals/:problemGoalId` | Get the problem-goal mapping and goal |
| `GET /problem-goals/:problemGoalId/questions` | List questions in display order |
| `GET /questions/:questionId` | Get one public question |
| `GET /resources?type=VIDEO` | List active resources; optional type filter |
| `GET /resources/:resourceId` | Get one active resource |
| `GET /problem-goals/:problemGoalId/resources` | List mapped resources in display order |
| `GET /problem-goals/:problemGoalId/action-plan` | Get the action plan for a goal |
| `GET /action-plans/:actionPlanId` | Get an action plan by workbook template code |

Collection responses have the shape
`{ "success": true, "data": [...], "meta": { "total": n } }`. Item responses
use `{ "success": true, "data": { ... } }`. Unknown or inactive IDs return
404. Unsupported resource types return 400; supported type codes are
`VIDEO`, `TOOL`, `THUMBNAIL`, and `IMAGE`.

Question responses intentionally expose only the question, option IDs/keys,
and option text. They do not include the correct answer, answer feedback, or
key takeaway that could disclose correctness.

## Data source and limitations

`DATA_SOURCE=mock` is the current supported mode and is the default.
`DATA_SOURCE=database` fails explicitly because database-backed API reads
have not been implemented. Mock IDs use stable workbook codes. Empty URLs
remain `null`; asset records are not fabricated. See
[workbook-mapping.md](../database/workbook-mapping.md) for missing media and
the image-reference conversion needed before database seeding.

User-specific walkthrough writes and progress reads are not implemented in
this mock content API. Their persistence models belong to progress-service.
No Flutter files were changed; client integration remains separate.
