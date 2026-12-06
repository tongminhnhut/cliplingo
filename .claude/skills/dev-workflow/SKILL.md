---
name: dev-workflow
description: Builds one task end to end — analysis, architecture if needed, data layer, Cubit, UI, a quick static check, then builds and opens the app on an Android emulator / iOS simulator — by delegating to the specialist subagents, which pass work to each other through handoff files. Tests are not run here: they run in /dev-review (when the user wants the PR) or via /test-engineer. Commits a checkpoint after each stage and reports progress to /workflow-monitor. Code review and the pull request are a separate step: /dev-review. Resumable. Add the word auto to skip the plan-approval gate.
argument-hint: "[TASK-ID] [auto] [task description]"
disable-model-invocation: true
---

# Development workflow (orchestrator)

Arguments: $ARGUMENTS

You are the orchestrator. You never write production code or tests yourself. You decide which agent runs next, give it a short prompt, and read the shared files to decide what happens after.

This pipeline ends with the app running on an emulator/simulator. It does **not** review the code, run the test-engineer or the test suite, push or open a pull request — the user does that later with `/dev-review <TASK-ID>` (review + tests of the changed code + PR) or `/test-engineer`. Feedback on a finished task goes through `/rework <TASK-ID> <feedback>`.

## Pipeline helper
All helper calls run from the project root and must use exactly this prefix (it is pre-approved):
- Stage changes, for `/workflow-monitor`: `node .claude/scripts/wf.mjs stage <TASK-ID> <stage> <start|done|skipped|gate|blocked> ["short note"]`
  Stages of this pipeline: `setup`, `analysis`, `architecture`, `implementation`, `tests`, `final-check`, `emulator` (and `review`, `pr`, `rework` in the other commands). Report `start` when a stage begins and `done`/`skipped`/`blocked` when it ends; `gate` while you wait for the user.
- Checkpoint commit: `node .claude/scripts/wf.mjs checkpoint <TASK-ID> <stage> "<type>(<scope>): <summary> [<TASK-ID>]"` — a Conventional Commit describing what the stage added. The script commits everything not ignored, and refuses on the default branch or when a secret-like file (`.env*`, keystores, `key.properties`, `config/prod.json`…) would be committed. If it refuses, stop and show the user.
- Final check: `node .claude/scripts/wf.mjs final-check <TASK-ID> [--no-tests | --full]` — runs the steps in `.claude/dev-workflow.json`. Default: only the tests of changed code and no build; `--no-tests` skips tests too (used here); `--full` adds the whole suite and the build (only when the user asks).
- Changed tests: `node .claude/scripts/wf.mjs changed-tests [--run]` — lists (or runs) the test files that cover the ticket's changes.
- Emulator run: `node .claude/scripts/wf.mjs emulator <TASK-ID> [android|ios]` — run it with a 10-minute Bash timeout; the first iOS build alone can take several minutes.
The helper commands for final check and emulator report their own stage events.

## 0. Setup
1. Parse the arguments: the TASK-ID (first token that looks like an ID, e.g. `PROJ-123`; otherwise make a slug like `TASK-order-list`), whether the word `auto` is present, and the description (the rest).
2. `stage <TASK-ID> setup start`, and tell the user in one line that they can watch the run with `/workflow-monitor`.
3. Preconditions — if one fails, report `stage setup blocked`, tell the user the exact command that fixes it, and stop:
   - `git rev-parse --verify HEAD` succeeds (a git repository with at least one commit).
   - `pubspec.yaml` exists.
   - If `.fvmrc` exists, `flutter --version` reports the version pinned in it (the SessionStart hook puts the pinned SDK first on PATH). If it does not, use `fvm flutter` / `fvm dart` in every command and add "use `fvm flutter` / `fvm dart` for all commands" to every delegation prompt.
4. Branch: the default branch is `defaultBranch` in `.claude/dev-workflow.json` (fallback: `CLAUDE.md`). If `git branch --show-current` is the default branch, run `git checkout -b feature/<TASK-ID>-<slug>`.
5. **Project graph:** if the `graphify` CLI exists (`command -v graphify`), run `graphify update .` (AST only, no LLM cost, a few seconds) so agents can navigate with `graphify query` / `graphify def` instead of reading many files. If it is missing, continue without it.
6. **Resume check:** if `docs/tasks/<TASK-ID>/plan.md` already exists, read `plan.md` and `handoff.md`, tell the user in one line where the task stands, and continue from the first stage that is not finished. Do not redo finished stages.
   If **every** stage here is already finished, do nothing: tell the user the task is built and that `/dev-review <TASK-ID>` reviews it and opens the PR, and `/rework <TASK-ID> <feedback>` handles feedback. Then stop.
7. `stage <TASK-ID> setup done`.

## How to delegate (every stage)
- Run each subagent in the **foreground** and wait for its result before deciding the next step.
- Prompt template (keep it this short; the agent reads the files itself):
  > Task `<TASK-ID>`. Do plan items #<n>, #<m>. Read spec.md, plan.md and handoff.md in docs/tasks/<TASK-ID>/ first and append your handoff entry when done.
  Always keep the literal "Task `<TASK-ID>`" at the start — the monitor uses it to link the run to the task.
  If `graphify-out/graph.json` exists, add one line: "Use `graphify query/def/callers/outline` before grepping or reading many files; run `graphify update .` after you change code."
- Models are set in each agent's frontmatter (task-analyst on Opus, all others on Sonnet). Do not override them.
- After each agent returns, read its new `handoff.md` entry and the Status column in `plan.md`. Do not trust the summary alone.
- If an item is `BLOCKED`, report `stage <TASK-ID> <current stage> blocked "<question>"`, stop the pipeline and show the user the blocker question. Resume when they answer.
- Post one status line to the user after each stage, e.g. `✅ LOGIC done — OrdersCubit (load, loadMore), 9 tests passing`.
- **Shared registration files** — `lib/app/di.dart`, `lib/app/router.dart`, `lib/l10n/arb/*.arb`, `pubspec.yaml` — are edited by one agent at a time. Never let two running agents own them.
- **Fix owner by path** (used by the final check and emulator stages): `data/` or `domain/` → api-developer, `presentation/cubit/` → logic-developer, other `presentation/` → ui-developer, `test/` → test-engineer, build, platform folders (`android/`, `ios/`), config, DI or dependencies → architect.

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
Do not run test-engineer or any extra test run. Each developer agent already tests its own layer, and the SubagentStop hook runs `flutter analyze` plus only the test files that agent changed. Report `stage tests skipped "runs in /dev-review or via /test-engineer"`. Never run the whole suite (`flutter test` with no file arguments) unless the user asks.

## Stage 5 — Quick static check
`node .claude/scripts/wf.mjs final-check <TASK-ID> --no-tests`. It runs `flutter pub get`, code generation, `flutter gen-l10n`, the format check and `flutter analyze` — no tests, no build (the emulator stage builds the app).
- On failure, read the printed tail and delegate the fix to the owner by path, then rerun. At most 2 fix attempts; after that, show the user the failure and stop.
- If fixes were needed, checkpoint (`fix(<scope>): static check [<TASK-ID>]`).

## Stage 6 — Run on emulator / simulator
`node .claude/scripts/wf.mjs emulator <TASK-ID>`. For each platform in `emulator.platforms` of `.claude/dev-workflow.json` that the project has, it reuses a running emulator/simulator or boots one, builds and installs the debug app with `flutter run --no-resident`, opens it, and saves a screenshot to `.dev-workflow/screens/` (shown on `/workflow-monitor`).
- Look at each screenshot it saved (Read the PNG) and check that the screen of this task, or at least the app, is visible and not a red error screen. Mention what you see in one line per platform.
- Exit code 0 with a "warning: … unavailable" line: the app ran on at least one platform; another platform's emulator could not start (environment). Continue, and pass the printed fix hint to the user in the summary.
- Exit code 2: no emulator/simulator could be started at all — an environment problem (broken AVD/system image, no simulator, Xcode/CocoaPods/Android SDK missing). It is not a code bug: show the user the printed hint and stop.
- Exit code 1: the app failed to build or launch. Read the printed tail; code or platform-config failures go to the owner by path, then rerun only the failed platform (`... emulator <TASK-ID> <platform>`). At most 2 fix attempts.
- If fixes were needed, checkpoint (`fix(<scope>): run on <platform> [<TASK-ID>]`).
The emulator keeps running afterwards so the user can try the feature.

## Final summary to the user
- What was built, by layer
- Acceptance criteria: met / not met (as far as tests and the screenshots show)
- Tests: written by the developer agents; not run beyond their own gate. test-engineer and the changed-code test run happen in `/dev-review`. Static check result
- Emulator/simulator result per platform, with the screenshot paths
- Checkpoint commits on the branch
- Next step, always: "Try it on the emulator. Then `/dev-review <TASK-ID>` reviews the code, tests the changed code and opens the pull request on GitHub; `/rework <TASK-ID> <feedback>` applies feedback; `/dev-skills` lists every command."
