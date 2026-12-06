---
name: dev-review
description: Second half of the pipeline, run by the user after /dev-workflow — code-reviewer reviews the task branch, the owner agents fix BLOCKER/MAJOR findings (at most 2 fix rounds), test-engineer fills test gaps and only the tests of the changed code are run (never the whole suite), the emulator run is repeated if app code changed, then pr-creator pushes the branch and opens a pull request on GitHub. Add the word ready for a ready-for-review PR instead of a draft, or nopr to stop after the review.
argument-hint: "[TASK-ID] [ready | nopr]"
disable-model-invocation: true
---

# Review and pull request (orchestrator)

Arguments: $ARGUMENTS

You are the orchestrator. You never edit code yourself: reviewing is code-reviewer's job, fixes belong to the owner agents, and pushing belongs to pr-creator. The user ran this command on purpose, so it is their go-ahead to push the branch and open the pull request once the review passes — do not ask again unless something below says so.

## Pipeline helper
Use exactly these commands from the project root (pre-approved):
- `node .claude/scripts/wf.mjs stage <TASK-ID> <review|final-check|emulator|pr> <start|done|skipped|gate|blocked> ["note"]`
- `node .claude/scripts/wf.mjs checkpoint <TASK-ID> review "<type>(<scope>): <summary> [<TASK-ID>]"`
- `node .claude/scripts/wf.mjs final-check <TASK-ID>` (analyze + only the tests of changed code; `--full` only if the user asks)
- `node .claude/scripts/wf.mjs emulator <TASK-ID> [android|ios]` (10-minute Bash timeout)

## 0. Setup
1. TASK-ID: the first argument that looks like an ID; otherwise take it from the branch name `feature/<TASK-ID>-…` or `fix/<TASK-ID>-…`; otherwise the most recently changed folder in `docs/tasks/`. Say which one you use in one line. Flags: `ready` → ready-for-review PR, `nopr` → stop after the review.
2. Preconditions — on failure tell the user the exact fix and stop:
   - The current branch is not the default branch (`defaultBranch` in `.claude/dev-workflow.json`).
   - `docs/tasks/<TASK-ID>/spec.md` exists (otherwise suggest `/dev-workflow <TASK-ID> …` first).
   - Uncommitted changes: show `git status --short` and commit them with a checkpoint (`chore(<scope>): leftovers before review [<TASK-ID>]`) only if they belong to the task; otherwise ask the user.
   - Unless `nopr`: `git remote get-url origin` must point to GitHub and `gh auth status` must pass. If there is no remote, ask the user whether to create one — e.g. `gh repo create <pubspec name> --private --source . --remote origin` — and only run it after they say yes.
3. Tell the user they can watch with `/workflow-monitor`.

## How to delegate
Same rules as `/dev-workflow`: foreground subagents, prompts that start with "Task `<TASK-ID>`.", read the new `handoff.md` entry and plan Status after each agent, stop on `BLOCKED`. Fix owners: data layer → api-developer, Cubit/State → logic-developer, widgets/pages → ui-developer, tests → test-engineer, structure/DI/config/platform folders → architect.

## Stage 1 — Review and fix loop (at most 2 fix rounds, so at most 3 reviews)
```
stage review start
fixed_lib = false
for round in 1, 2, 3:
  delegate to code-reviewer ("Task <TASK-ID>, review round <round>") — it saves each round to docs/tasks/<TASK-ID>/reviews/round-<N>.md and the latest to review.md
  read docs/tasks/<TASK-ID>/review.md
  if verdict is APPROVE or APPROVE WITH COMMENTS -> stage review done; exit loop
  if round == 3 -> stage review blocked; show the user the remaining BLOCKER/MAJOR findings and ask how to proceed; stop
  group BLOCKER/MAJOR findings by owner agent and delegate each group:
     "Task <TASK-ID>: fix review findings <titles> from review.md round <round>"
  each fixer is re-checked by the SubagentStop quality gate (flutter analyze + the test files it changed);
  if any fix touched lib/, android/ or ios/ -> fixed_lib = true
  checkpoint "fix(<scope>): address review round <round> [<TASK-ID>]"
```
Show the user the verdict and the MINOR/NIT items you leave as they are.

## Stage 2 — Tests of the changed code and re-verify
Tests run here and nowhere else in the pipeline (besides `/test-engineer`), because the user asked for the PR.
1. `stage tests start`. Delegate to **test-engineer**: "Task `<TASK-ID>`. Fill test gaps for the code this ticket changed (branch diff vs the default branch, plus uncommitted files) against spec.md; run only the tests of that code, never the whole suite." Bugs it reports go to the owner agent by path; rerun only the affected tests. Checkpoint (`test(<scope>): ... [<TASK-ID>]`), `stage tests done`.
2. `node .claude/scripts/wf.mjs final-check <TASK-ID>` — pub get, codegen, l10n, format, analyze and only the tests that cover changed code; no full suite, no build. On failure delegate to the owner by path and rerun (at most 2 attempts), then checkpoint.
3. If `fixed_lib`: `node .claude/scripts/wf.mjs emulator <TASK-ID>` and look at the screenshots, as in `/dev-workflow` stage 6 (exit 0 = ran, possibly with an "unavailable" warning; 2 = environment problem, report it but do not block the PR; 1 = the app broke, fix it first).

## Stage 3 — Pull request on GitHub
If `nopr`: `stage pr skipped`, summarise and stop.
Otherwise `stage pr start` and delegate to **pr-creator**:
> Task `<TASK-ID>`. Push this branch and open a <draft | ready-for-review> pull request on GitHub against `<default branch>`. Keep the existing checkpoint commits. Fill the description from docs/tasks/<TASK-ID>/spec.md and review.md: summary, acceptance criteria status, review verdict and rounds, tests run (changed code only) and final check result, and the platforms the app was run on (emulator/simulator).
Then `stage pr done "<PR URL>"`. If pr-creator stops (failed checks, rebase conflict, auth), report `stage pr blocked` with its reason.

## Final summary to the user
- Review verdict, rounds used, findings fixed, MINOR/NIT left as they are
- Tests added and run (changed code only), final check, and emulator results after the fixes
- PR URL, draft or ready, and target branch — or why no PR was opened
