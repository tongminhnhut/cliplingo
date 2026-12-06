---
name: dev-workflow
description: Runs the pipeline for one task — analysis, architecture if needed, data layer, Cubit, UI, review-and-fix loop — by delegating to the specialist subagents, which pass work to each other through handoff files. Tests run only when the user asks for the PR (changed code only) or calls /test-engineer. Commits a checkpoint after each stage and reports progress to /workflow-monitor. Resumable. Add the word auto to skip the plan-approval gate.
argument-hint: "[TASK-ID] [auto] [task description]"
disable-model-invocation: true
---

# Development workflow (orchestrator)

Arguments: $ARGUMENTS

You are the orchestrator. You never write production code or tests yourself. You decide which agent runs next, give it a short prompt, and read the shared files to decide what happens after.

## Pipeline helper
All helper calls run from the project root and must use exactly this prefix (it is pre-approved):
- Stage changes, for `/workflow-monitor`: `node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["short note"]`
  Stages: `setup`, `analysis`, `architecture`, `implementation`, `tests`, `review`, `final-check`, `pr`, `rework`. Report `start` when a stage begins and `done`/`skipped`/`blocked` when it ends; `gate` while you wait for the user.
- Checkpoint commit: `node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> "<type>(<scope>): <summary> [<TASK-ID>]"` — a Conventional Commit describing what the stage added. The script commits everything not ignored, and refuses on the default branch or when a secret-like file (`.env*`, keystores, `key.properties`, `config/prod.json`…) would be committed. If it refuses, stop and show the user.
- Final check: `node .claude/scripts/wf.mjs final-check <TASK-ID> [--full]` — runs the steps in `.claude/dev-workflow.json`, by default with only the tests of changed code and without the build; `--full` adds the whole suite and the build.
- Changed tests: `node .claude/scripts/wf.mjs changed-tests [--run]` — lists (or runs) the test files that cover the ticket's changes.

## 0. Setup
1. Parse the arguments: the TASK-ID (first token that looks like an ID, e.g. `PROJ-123`; otherwise make a slug like `TASK-order-list`), whether the word `auto` is present, and the description (the rest).
2. `stage <TASK-ID> setup start`, and tell the user in one line that they can watch the run with `/workflow-monitor`.
3. Preconditions — if one fails, report `stage setup blocked`, tell the user the exact command that fixes it, and stop:
   - `git rev-parse --verify HEAD` succeeds (a git repository with at least one commit).
   - `pubspec.yaml` exists.
   - If `.fvmrc` exists, `flutter --version` reports the version pinned in it (the SessionStart hook puts `.fvm/flutter_sdk/bin` first on PATH). If it does not, use `fvm flutter` / `fvm dart` in every command and add "use `fvm flutter` / `fvm dart` for all commands" to every delegation prompt.
4. Branch: the default branch is `defaultBranch` in `.claude/dev-workflow.json` (fallback: `CLAUDE.md`). If `git branch --show-current` is the default branch, run `git checkout -b feature/<TASK-ID>-<slug>`.
5. **Project graph:** if the `graphify` CLI exists (`command -v graphify`), run `graphify update .` (AST only, no LLM cost, a few seconds) so agents can navigate with `graphify query` / `graphify def` instead of reading many files. If it is missing, continue without it.
6. **Resume check:** if `docs/tasks/<TASK-ID>/plan.md` already exists, read `plan.md`, `handoff.md` and `review.md`, tell the user in one line where the task stands, and continue from the first stage that is not finished. Do not redo finished stages.
   If **every** stage is already finished (all plan items `DONE`, review approved, PR exists), do not run anything: tell the user this task is complete and that feedback goes through `/rework <TASK-ID> <feedback>`. Then stop.
7. `stage <TASK-ID> setup done`.

## How to delegate (every stage)
- Run each subagent in the **foreground** and wait for its result before deciding the next step.
- Prompt template (keep it this short; the agent reads the files itself):
  > Task `<TASK-ID>`. Do plan items #<n>, #<m>. Read spec.md, plan.md and handoff.md in docs/tasks/<TASK-ID>/ first and append your handoff entry when done.
  Always keep the literal "Task `<TASK-ID>`" at the start — the monitor uses it to link the run to the task.
  If `graphify-out/graph.json` exists, add one line: "Use `graphify query/def/callers/outline` before grepping or reading many files; run `graphify update .` after you change code."
- Models: task-analyst runs on Opus; every other agent runs on Sonnet (set in each agent's frontmatter). Do not override.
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

## Stage 4 — Tests (on demand, not automatic)
The pipeline does **not** run test-engineer or any extra test run here. Each developer agent already tests its own layer, and the SubagentStop hook runs `flutter analyze` plus only the test files that agent changed. Report `stage tests skipped "runs at PR step or via /test-engineer"` and go on. Never run the full suite (`flutter test` with no file arguments) anywhere in this pipeline unless the user asks for `--full`.

## Stage 5 — Review and fix loop (at most 2 fix rounds, so at most 3 reviews)
```
stage review start
for round in 1, 2, 3:
  delegate to code-reviewer ("Task <TASK-ID>, review round <round>") — it saves each round to docs/tasks/<TASK-ID>/reviews/round-<N>.md and the latest to review.md
  read docs/tasks/<TASK-ID>/review.md
  if verdict is APPROVE or APPROVE WITH COMMENTS -> stage review done; exit loop
  if round == 3 -> stage review blocked; show the user the remaining BLOCKER/MAJOR findings and ask how to proceed; stop
  group BLOCKER/MAJOR findings by owner agent (data layer -> api-developer, Cubit/State -> logic-developer,
  widgets -> ui-developer, tests -> test-engineer, structure/DI/config -> architect) and delegate each group:
     "Task <TASK-ID>: fix review findings <titles> from review.md round <round>"
  each fixer is re-checked by the SubagentStop quality gate (flutter analyze + the test files it changed);
  checkpoint "fix(<scope>): address review round <round> [<TASK-ID>]"
```

## Stage 6 — Tests and pull / merge request (only when the user wants the PR)
`stage pr gate "waiting for approval: test changed code + push"`. **GATE — always ask the user, even in `auto` mode:** "Chạy test phần đã đổi rồi push và tạo PR?" Do nothing in this stage until they say yes. On yes:
1. `stage tests start`. Delegate to **test-engineer** (scope: only the code changed by this ticket — it finds gaps against spec.md, adds only missing tests and runs only the tests of changed files). If it reports bugs, delegate each fix to the owner by path (`data/`,`domain/` → api-developer; `presentation/cubit/` → logic-developer; other `presentation/` → ui-developer; `test/` → test-engineer), then rerun only the affected test files. Checkpoint `test(<scope>): ... [<TASK-ID>]`. `stage tests done`.
2. `node .claude/scripts/wf.mjs final-check <TASK-ID>` — runs pub get, codegen, l10n, format, analyze and **only the tests that cover changed code** (changed `*_test.dart` plus `test/<path>_test.dart` of each changed `lib/` file). No full suite and no build. Add `--full` only if the user asks. On failure: delegate the fix to the owner, rerun; at most 2 fix attempts, then show the failure and stop. Checkpoint if fixes were needed (`fix(<scope>): final check [<TASK-ID>]`).
3. `stage pr start`, delegate to **pr-creator**, `stage pr done`.

## Final summary to the user
- What was built, by layer
- Acceptance criteria: met / not met
- Tests: written by the developer agents; test-engineer and the changed-code check run at the PR step (say if they have not run yet)
- Review verdict, rounds used, and accepted MINOR/NIT items
- Checkpoint commits on the branch
- PR/MR link, or the command to run next
- Reminder: feedback after this point goes through `/rework <TASK-ID> <feedback>`
