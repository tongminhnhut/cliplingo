---
name: review
description: Review the current branch against the default branch and return prioritized findings with a verdict.
argument-hint: "[optional: TASK-ID, path, or focus area]"
disable-model-invocation: true
context: fork
agent: code-reviewer
background: false
---

Review the changes on the current branch compared with the default branch named in `CLAUDE.md`, including uncommitted and untracked files.

Extra focus or task ID (may be empty): $ARGUMENTS

If a task ID is given, check the change against `docs/tasks/<TASK-ID>/spec.md`. Return the full report in the `code-review` skill format.
