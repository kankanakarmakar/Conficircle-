# Conficircle Content Service — Flutter Frontend Integration Guide

This document describes how the Flutter frontend consumes the **Conficircle Content Service** REST API directly over public HTTPS.

---

## 1. Base URL

```text
https://conficircle-production.up.railway.app
```

> Production public HTTPS domain on Railway. Do not include a trailing slash.

- **Protocol**: HTTPS (JSON responses, `Content-Type: application/json; charset=utf-8`)
- **API Gateway required?**: **No** for current read-only content consumption. The Flutter mobile app can call Content Service directly until the API Gateway is deployed.

---

## 2. Authentication & Headers

- **Authentication**: **None required** for all current `GET` health and walkthrough endpoints.
- **Required headers**: None (standard `Accept: application/json` is recommended).
- **Optional headers**: `x-request-id` (if sent, useful for tracing requests in logs).

---

## 3. Available Endpoints

All endpoints are read-only `GET` requests.

### Health

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/health` | Service health and version check |

### Level 1 → Level 4 Content Hierarchy

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/life-areas` | List active Level 1 life areas |
| `GET` | `/life-areas/:lifeAreaId` | Get a single life area (e.g. `L1-001`) |
| `GET` | `/life-areas/:lifeAreaId/need-dimensions` | List active Level 2 need dimensions for a life area |
| `GET` | `/need-dimensions/:needDimensionId` | Get a single need dimension (e.g. `L2-001`) |
| `GET` | `/need-dimensions/:needDimensionId/problem-areas` | List active Level 3 problem areas for a need dimension |
| `GET` | `/problem-areas/:problemAreaId` | Get a single problem area (e.g. `L3-001`) |
| `GET` | `/problem-areas/:problemAreaId/problems` | List active Level 4 problems for a problem area |
| `GET` | `/problems/:problemId` | Get a single problem (e.g. `P002`) |

### Goals & Problem-Goal Mappings

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/problems/:problemId/goals` | List active goals for a problem ordered by `goalSlot` |
| `GET` | `/goals/:goalId` | Get a single goal (e.g. `P002-G01`) |
| `GET` | `/problem-goals/:problemGoalId` | Get a problem-goal mapping with embedded `goal` (e.g. `L4G-P002-01`) |

### Scenario Questions (Public)

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/problem-goals/:problemGoalId/questions` | List ordered public questions and options for a problem-goal |
| `GET` | `/questions/:questionId` | Get a single public question and its options (e.g. `Q-P002-01`) |

> **Security note**: Answer keys (`bestOptionKey`) and feedback messages (`rightAnswerMessage`, `wrongAnswerMessage`) are intentionally omitted from public question responses.

### Resources (Videos, Tools, Thumbnails)

| Method | Path | Query Parameters | Description |
| --- | --- | --- | --- |
| `GET` | `/resources` | `type` *(optional)*: `VIDEO`, `TOOL`, `THUMBNAIL`, `IMAGE` (case-insensitive) | List active resources, optionally filtered by type |
| `GET` | `/resources/:resourceId` | — | Get a single active resource (e.g. `R-P001-T01`) |
| `GET` | `/problem-goals/:problemGoalId/resources` | — | List ordered resources mapped to a problem-goal |

### Action Plans

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/problem-goals/:problemGoalId/action-plan` | Get the action plan template for a problem-goal |
| `GET` | `/action-plans/:actionPlanId` | Get an action plan template by ID (e.g. `APT-P002-01`) |

---

## 4. Response Formats & Sample Payloads

### Collection Envelope

All list endpoints return:

```json
{
  "success": true,
  "data": [ ... ],
  "meta": {
    "total": 1
  }
}
```

### Single-Item Envelope

All single-record endpoints return:

```json
{
  "success": true,
  "data": { ... }
}
```

### Sample: `GET /health`

```json
{
  "status": "ok",
  "service": "conficircle.content-service",
  "version": "0.1.0",
  "timestamp": "2026-12-20T00:00:00.000Z"
}
```

### Sample: `GET /life-areas`

```json
{
  "success": true,
  "data": [
    {
      "id": "L1-001",
      "name": "Work & Career",
      "description": null,
      "displayOrder": 1,
      "isActive": true
    }
  ],
  "meta": {
    "total": 1
  }
}
```

### Sample: `GET /problem-goals/L4G-P002-01/questions`

```json
{
  "success": true,
  "data": [
    {
      "id": "Q-P002-01",
      "questionText": "Your presentation to senior stakeholders starts in 15 minutes...",
      "displayOrder": 1,
      "options": [
        { "id": "Q-P002-01:A", "key": "A", "text": "..." },
        { "id": "Q-P002-01:B", "key": "B", "text": "..." },
        { "id": "Q-P002-01:C", "key": "C", "text": "..." },
        { "id": "Q-P002-01:D", "key": "D", "text": "..." }
      ]
    }
  ],
  "meta": {
    "total": 3
  }
}
```

### Sample: `GET /action-plans/APT-P002-01`

```json
{
  "success": true,
  "data": {
    "id": "APT-P002-01",
    "problemGoalId": "L4G-P002-01",
    "suggestedAction": "Rehearse a 20-second opening for my next senior presentation.",
    "suggestedTimeframeText": "Before my next senior presentation. If one is not scheduled, practise within the next seven days.",
    "achievementValidationExample": "I can state the decision and my recommendation in 20 seconds. A colleague who hears it can repeat both back.",
    "beforeActionImageResourceId": "IMG-P002-AP01-BEFORE",
    "afterActionImageResourceId": "IMG-P002-AP01-AFTER",
    "motivationalMessage": "A short rehearsal gives you a clear first line to come back to, even when you’re nervous.",
    "reviewImageResourceId": "IMG-P002-AP-REVIEW",
    "taskReminderImageResourceId": "IMG-P002-AP-TASK",
    "customOnscreenMessage": "Save your opening rehearsal as a task if you’d like to come back to it before the presentation.",
    "taskSavedWithoutReminderMessage": "Your opening rehearsal task is saved.",
    "taskSavedWithReminderMessage": "Your opening rehearsal task and reminder are saved."
  }
}
```

---

## 5. Error Response Formats

Standard NestJS JSON error format:

### `400 Bad Request` (e.g., `GET /resources?type=unknown`)

```json
{
  "message": "Unsupported resource type \"unknown\". Expected VIDEO, TOOL, THUMBNAIL, or IMAGE.",
  "error": "Bad Request",
  "statusCode": 400
}
```

### `404 Not Found` (e.g., `GET /problems/unknown`)

```json
{
  "message": "Problem unknown not found",
  "error": "Not Found",
  "statusCode": 404
}
```

### `503 Service Unavailable` (Database temporarily unavailable)

```json
{
  "message": "Content database unavailable while executing getLifeAreas",
  "error": "Service Unavailable",
  "statusCode": 503
}
```

---

## 6. Example Flutter HTTP GET Request

Add `http: ^1.2.0` to `pubspec.yaml`:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;

class ContentApiClient {
  ContentApiClient({required this.baseUrl});

  final String baseUrl;

  Future<List<Map<String, dynamic>>> fetchLifeAreas() async {
    final uri = Uri.parse('$baseUrl/life-areas');
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load life areas (${response.statusCode}): ${response.body}',
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>;
    return data.cast<Map<String, dynamic>>();
  }
}
```

---

## 7. Important Notes for the Frontend Team

1. **IDs are stable external codes**: Use the string `id` returned by each endpoint (e.g. `L1-001`, `P002`, `L4G-P002-01`, `APT-P002-01`) when navigating to child endpoints.
2. **Nullable media URLs**: Some `video.url`, `video.thumbnail.url`, and `tool.fileUrl` values are currently `null` (pending media upload). Handle `null` gracefully in the UI.
3. **Image resource codes**: Action plan image fields (`beforeActionImageResourceId`, `afterActionImageResourceId`, `reviewImageResourceId`, `taskReminderImageResourceId`) return string asset codes (e.g. `IMG-P002-AP01-BEFORE`) for client-side or future CDN asset mapping.
4. **Flutter Mobile vs. Flutter Web**:
   - **Flutter Mobile (Android / iOS)**: Ready to consume Content Service directly over HTTPS.
   - **Flutter Web**: CORS headers are not currently enabled on Content Service (`app.enableCors()` is not set in `main.ts`). If the frontend team tests on Flutter Web directly against Content Service, request enabling CORS or routing through the API Gateway.
5. **No answer keys in public responses**: Question correctness evaluation belongs on the backend (Assessment Service), not in the Flutter client.
