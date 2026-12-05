---
name: dev-workflow
description: Runs the full pipeline for one task — analysis, architecture if needed, data layer, Cubit, UI, test gap-filling, review-and-fix loop, final integration check and a draft PR/MR — by delegating to the specialist subagents, which pass work to each other through handoff files. Commits a checkpoint after each stage and reports progress to /workflow-monitor. Resumable. Add the word auto to skip the plan-approval gate.
argument-hint: "[TASK-ID] [auto] [task description]"
disable-model-invocation: true
---

# Development workflow (orchestrator)

Arguments: $ARGUMENTS

You are the orchestrator. You never write production code or tests yourself. You decide which agent runs next, give it a short prompt, and read the shared files to decide what happens after.

## Pipeline helper
All helper calls run from the project root and must use exactly this prefix (it is pre-approved):
- Stage changes, for `/workflow-monitor`: `node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["short note"]`
  Stages: `setup`, `analysis`, `architecture`, `implementation`, `tests`, `review`, `final-check`, `pr`. Report `start` when a stage begins and `done`/`skipped`/`blocked` when it ends; `gate` while you wait for the user.
- Checkpoint commit: `node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> "<type>(<scope>): <summary> [<TASK-ID>]"` — a Conventional Commit describing what the stage added. The script commits everything not ignored, and refuses on the default branch or when a secret-like file (`.env*`, keystores, `key.properties`, `config/prod.json`…) would be committed. If it refuses, stop and show the user.
- Final check: `node .claude/scripts/wf.mjs final-check <TASK-ID>` — runs the steps in `.claude/dev-workflow.json`.

## 0. Setup
1. Parse the arguments: the TASK-ID (first token that looks like an ID, e.g. `PROJ-123`; otherwise make a slug like `TASK-order-list`), whether the word `auto` is present, and the description (the rest).
2. `stage <TASK-ID> setup start`, and tell the user in one line that they can watch the run with `/workflow-monitor`.
3. Preconditions — if one fails, report `stage setup blocked`, tell the user the exact command that fixes it, and stop:
   - `git rev-parse --verify HEAD` succeeds (a git repository with at least one commit).
   - `pubspec.yaml` exists.
   - If `.fvmrc` exists, `flutter --version` reports the version pinned in it (the SessionStart hook puts `.fvm/flutter_sdk/bin` first on PATH). If it does not, use `fvm flutter` / `fvm dart` in every command and add "use `fvm flutter` / `fvm dart` for all commands" to every delegation prompt.
4. Branch: the default branch is `defaultBranch` in `.claude/dev-workflow.json` (fallback: `CLAUDE.md`). If `git branch --show-current` is the default branch, run `git checkout -b feature/<TASK-ID>-<slug>`.
5. **Resume check:** if `docs/tasks/<TASK-ID>/plan.md` already exists, read `plan.md`, `handoff.md` and `review.md`, tell the user in one line where the task stands, and continue from the first stage that is not finished. Do not redo finished stages.
6. `stage <TASK-ID> setup done`.

## How to delegate (every stage)
- Run each subagent in the **foreground** and wait for its result before deciding the next step.
- Prompt template (keep it this short; the agent reads the files itself):
  > Task `<TASK-ID>`. Do plan items #<n>, #<m>. Read spec.md, plan.md and handoff.md in docs/tasks/<TASK-ID>/ first and append your handoff entry when done.
  Always keep the literal "Task `<TASK-ID>`" at the start — the monitor uses it to link the run to the task.
- After each agent returns, read its new `handoff.md` entry and the Status column in `plan.md`. Do not trust the summary alone.
- If an item is `BLOCKED`, report `stage <TASK-ID> <current stage> blocked "<question>"`, stop the pipeline and show the user the blocker question. Resume when they answer.
- Post one status line to the user after each stage, e.g. `✅ LOGIC done — OrdersCubit (load, loadMore), 9 tests passing`.
- **Shared registration files** — `lib/app/di.dart`, `lib/app/router.dart`, `lib/l10n/arb/*.arb`, `pubspec.yaml` — are edited by one agent at a time. Never let two running agents own them.

## Stage 1 — Analysis
`stage analysis start`. If `plan.md` does not exist, delegate to **task-analyst** with the TASK-ID and the description. If the description or ticket contains a design reference (Figma URL, screenshot path), pass it on so it lands under **Design** in `spec.md`.
Show the user the work-item table and open questions.
- Without `auto`: `stage analysis gate "waiting for plan approval"`, then **GATE — stop and wait for the user to approve the plan or answer questions.**
- With `auto`: continue unless there are open questions marked as blocking.
`stage analysis done` once approved.

## Stage 2 — Architecture
Only if the plan has ARCH items not `DONE`: `stage architecture start`, delegate them to **architect**, then checkpoint (`feat(<scope>): <module> skeleton [<TASK-ID>]`) and `stage architecture done`. Otherwise `stage architecture skipped`.

## Stage 3 — Implementation
`stage implementation start "<API → LOGIC → UI>"`. Delegate the remaining items by tag, in dependency order: API → **api-developer**, LOGIC → **logic-developer**, UI → **ui-developer**.
- Run items in parallel only when all three hold: the plan marks them parallel, plan.md's "Interfaces agreed between layers" defines the interfaces they share, and they own different files. Tell each parallel agent: "Do not edit lib/app/di.dart, lib/app/router.dart, ARB files or pubspec.yaml; list the registrations you need under Notes." When both return, delegate one short follow-up to the later-layer agent to make all of those registrations.
- Otherwise run them one after another; each agent picks up the previous agent's contract from `handoff.md`.
- Checkpoint after each layer that changed files (e.g. `feat(orders): data layer [PROJ-45]`, `feat(orders): OrdersCubit [PROJ-45]`, `feat(orders): order list UI [PROJ-45]`). `stage implementation done`.

## Stage 4 — Tests (gap filling)
`stage tests start`. Delegate to **test-engineer**:
> Task `<TASK-ID>`. Fill test gaps for the whole change. The developers already wrote unit, bloc and widget tests for their own layers; compare the acceptance criteria and edge cases in spec.md against those tests and add only what is missing (cross-layer flows, error paths, boundaries). Do not rewrite existing tests. Also do plan items #<TEST items>.
If it reports bugs, delegate each fix to the agent that owns the layer, then run **test-engineer** once more only to confirm those bugs.
Checkpoint (`test(<scope>): ... [<TASK-ID>]`), `stage tests done`.

## Stage 5 — Review and fix loop (at most 2 fix rounds, so at most 3 reviews)
```
stage review start
for round in 1, 2, 3:
  delegate to code-reviewer ("Task <TASK-ID>, review round <round>")
  read docs/tasks/<TASK-ID>/review.md
  if verdict is APPROVE or APPROVE WITH COMMENTS -> stage review done; exit loop
  if round == 3 -> stage review blocked; show the user the remaining BLOCKER/MAJOR findings and ask how to proceed; stop
  group BLOCKER/MAJOR findings by owner agent (data layer -> api-developer, Cubit/State -> logic-developer,
  widgets -> ui-developer, tests -> test-engineer, structure/DI/config -> architect) and delegate each group:
     "Task <TASK-ID>: fix review findings <titles> from review.md round <round>"
  each fixer is re-checked by the SubagentStop quality gate (flutter analyze + changed tests);
  if a fix changed Cubit/State or repository behaviour, run test-engineer once for the touched code
  checkpoint "fix(<scope>): address review round <round> [<TASK-ID>]"
```

## Stage 6 — Final integration check
`node .claude/scripts/wf.mjs final-check <TASK-ID>` (it reports its own stage events). It runs, as configured: `flutter pub get`, code generation, `flutter gen-l10n`, format check, `flutter analyze`, the **full** test suite and a debug build.
- On failure, read the printed tail and delegate the fix to the owner by path: `data/` or `domain/` → api-developer, `presentation/cubit/` → logic-developer, other `presentation/` → ui-developer, `test/` → test-engineer, build, config, DI or dependencies → architect. Then rerun the final check. At most 2 fix attempts; after that, show the user the failure and stop.
- If fixes were needed, checkpoint (`fix(<scope>): final check [<TASK-ID>]`).

## Stage 7 — Pull / merge request
`stage pr gate "waiting for push approval"`. **GATE — always ask the user before pushing, even in `auto` mode.** On yes: `stage pr start`, delegate to **pr-creator**, then `stage pr done`.

## Final summary to the user
- What was built, by layer
- Acceptance criteria: met / not met
- Tests added and results; final check result
- Review verdict, rounds used, and accepted MINOR/NIT items
- Checkpoint commits on the branch
- PR/MR link, or the command to run next
