---
name: team-review
description: Parallel review of the current branch by an agent team — three reviewers with different lenses who message each other, challenge findings, and agree on one verdict. Requires agent teams (CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1) in an interactive session.
argument-hint: "[TASK-ID]"
disable-model-invocation: true
---

# Team review

Task: $ARGUMENTS

If agent teams are not enabled in this session, tell the user to restart with
`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 claude` and stop. Do not fall back to subagents silently.

## 1. Spawn the team
Create an agent team with three teammates, each using the **code-reviewer** agent type, named exactly:

| Name | Lens |
|---|---|
| `security` | secrets, token storage, input validation, deep links/WebViews, logging of personal data, new packages |
| `state` | Cubit and State rules from project-conventions: isClosed after await, guards, props completeness, copyWith, close(), stale responses, Result/Failure handling, data-layer mapping |
| `ui-tests` | widgets, BlocBuilder/Listener usage, four screen states, l10n, accessibility, performance, and the quality of bloc_test / widget tests |

Give each teammate this spawn prompt (fill in the TASK-ID and lens):
> You are the `<name>` reviewer for task `<TASK-ID>`. First load the `code-review` and `project-conventions` skills with the Skill tool (they are not preloaded for teammates). Review the diff against the default branch, including uncommitted and untracked files, **only through your lens**. When you find something that belongs to another lens, send it to that teammate by name instead of reporting it yourself. When you receive another reviewer's BLOCKER, try to disprove it; reply with "confirmed" or your counter-evidence. Do not edit any files. When done, send your findings to the lead in the `code-review` finding format.

## 2. While they work
Wait for all three teammates to finish. Do not review the code yourself in the meantime.

## 3. Merge
1. Combine the findings, remove duplicates, and drop any BLOCKER that a teammate disproved with evidence.
2. Write one report in the `code-review` format to `docs/tasks/<TASK-ID>/review.md` (or `docs/reviews/<branch>.md` if there is no TASK-ID), with a "Reviewed by: security, state, ui-tests" line.
3. Append a `handoff.md` entry if the task folder exists.
4. Ask each teammate to shut down.
5. Show the user the verdict and the BLOCKER/MAJOR list.
