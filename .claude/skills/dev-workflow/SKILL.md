---
name: dev-workflow
description: Runs the full pipeline for one task — analysis, architecture if needed, data layer, Cubit, UI, tests, review-and-fix loop, and a draft PR/MR — by delegating to the specialist subagents, which pass work to each other through handoff files. Resumable. Add the word auto to skip the plan-approval gate.
argument-hint: "[TASK-ID] [auto] [task description]"
disable-model-invocation: true
---

# Development workflow (orchestrator)

Arguments: $ARGUMENTS

You are the orchestrator. You never write production code or tests yourself. You decide which agent runs next, give it a short prompt, and read the shared files to decide what happens after.

## 0. Setup
1. Parse the arguments: the TASK-ID (first token that looks like an ID, e.g. `PROJ-123`; otherwise make a slug like `TASK-order-list`), whether the word `auto` is present, and the description (the rest).
2. Make sure the work happens on a feature branch: if `git branch --show-current` is the default branch from `CLAUDE.md`, run `git checkout -b feature/<TASK-ID>-<slug>`.
3. **Resume check:** if `docs/tasks/<TASK-ID>/plan.md` already exists, read `plan.md`, `handoff.md` and `review.md`, tell the user in one line where the task stands, and continue from the first stage that is not finished. Do not redo finished stages.

## How to delegate (every stage)
- Run each subagent in the **foreground** and wait for its result before deciding the next step.
- Prompt template (keep it this short; the agent reads the files itself):
  > Task `<TASK-ID>`. Do plan items #<n>, #<m>. Read spec.md, plan.md and handoff.md in docs/tasks/<TASK-ID>/ first and append your handoff entry when done.
- After each agent returns, read its new `handoff.md` entry and the Status column in `plan.md`. Do not trust the summary alone.
- If an item is `BLOCKED`, stop the pipeline and show the user the blocker question. Resume when they answer.
- Post one status line to the user after each stage, e.g. `✅ LOGIC done — OrdersCubit (load, loadMore), 9 tests passing`.

## Stage 1 — Analysis
If `plan.md` does not exist, delegate to **task-analyst** with the TASK-ID and description.
Show the user the work-item table and open questions.
- Without `auto`: **GATE — stop and wait for the user to approve the plan or answer questions.**
- With `auto`: continue unless there are open questions marked as blocking.

## Stage 2 — Architecture
Only if the plan has ARCH items not `DONE`: delegate them to **architect**.

## Stage 3 — Implementation
Delegate the remaining items by tag, in dependency order: API → **api-developer**, LOGIC → **logic-developer**, UI → **ui-developer**.
- Items marked parallel in the plan, whose interfaces are defined in plan.md's "Interfaces agreed between layers", may run as parallel subagents, provided they own different files.
- Otherwise run them one after another; each agent picks up the previous agent's contract from `handoff.md`.

## Stage 4 — Tests
Delegate to **test-engineer** for the whole change.
If it reports bugs, delegate each fix to the agent that owns the layer, then run **test-engineer** once more.

## Stage 5 — Review and fix loop (max 2 fix rounds)
```
round = 1
loop:
  delegate to code-reviewer ("Task <TASK-ID>, review round <round>")
  read docs/tasks/<TASK-ID>/review.md
  if verdict is APPROVE or APPROVE WITH COMMENTS -> exit loop
  if round > 2 -> stop; show the user the remaining BLOCKER/MAJOR findings and ask how to proceed
  group BLOCKER/MAJOR findings by owner agent (data layer -> api-developer, Cubit/State -> logic-developer,
  widgets -> ui-developer, tests -> test-engineer) and delegate each group:
     "Task <TASK-ID>: fix review findings <titles> from review.md round <round>"
  round += 1
```

## Stage 6 — Pull / merge request
**GATE — always ask the user before pushing, even in `auto` mode.** On yes, delegate to **pr-creator**.

## Final summary to the user
- What was built, by layer
- Acceptance criteria: met / not met
- Tests added and results
- Review verdict, rounds used, and accepted MINOR/NIT items
- PR/MR link, or the command to run next
