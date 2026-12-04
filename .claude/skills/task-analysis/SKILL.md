---
name: task-analysis
description: Method for turning a ticket or feature request into a spec with acceptance criteria and an ordered, layer-tagged implementation plan. Use when analyzing, breaking down or estimating a task before coding.
---

# Task analysis

## Step 1 — Restate the goal
Write in two or three sentences: who needs this, what changes for them, and why. If you cannot, the task is not understood yet — list questions.

## Step 2 — Extract requirements
- **Functional**: each behaviour the user can observe.
- **Non-functional**: performance, security, offline, accessibility, analytics, localization.
- **Out of scope**: what this task deliberately does not do.

## Step 3 — Write acceptance criteria
Use Given / When / Then. Each criterion must be testable. Include at least one unhappy path (error, empty, invalid input, no permission) per feature.

## Step 4 — Map the codebase
Search the repository (Grep/Glob) for related screens, endpoints, models and tests. For each, record the path and whether it is **new**, **changed** or **reused**. Note existing patterns to copy.

## Step 5 — Plan work items
Break the work into items of at most ~half a day. Tag each with one layer and order them by dependency:

| Tag | Owner agent | Typical content |
|---|---|---|
| ARCH | architect | new feature module skeleton, routes, DI, core foundations |
| API | api-developer | Dio data source, DTOs, mappers, repository interface + impl |
| LOGIC | logic-developer | Cubit + State, validators, optional use cases |
| UI | ui-developer | Page/View, widgets, ARB strings, widget tests |
| TEST | test-engineer | test cases not covered by the items above |

Mark items that can run in parallel (for example API and UI against an agreed interface).

## Step 6 — Risks and questions
List technical risks (migrations, breaking API changes, performance, platform limits) with a mitigation, and open questions with who should answer them.

## Output
Write both files using the templates:
- [spec-template.md](spec-template.md) → `docs/tasks/<TASK-ID>/spec.md`
- [plan-template.md](plan-template.md) → `docs/tasks/<TASK-ID>/plan.md`

If there is no ticket ID, use a short slug such as `TASK-login-otp`.
