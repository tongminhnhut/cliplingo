---
name: analyze-task
description: Analyze one task or ticket and write its spec and plan, without implementing anything.
argument-hint: "[TASK-ID or task description]"
disable-model-invocation: true
context: fork
agent: task-analyst
background: false
---

Analyze this task and write `docs/tasks/<TASK-ID>/spec.md` and `plan.md`:

$ARGUMENTS

Return the summary, the work-item table and the open questions.
