---
name: rework
description: Handles feedback on a task that has already been built — PR review comments, QA findings, UI tweaks, bugs or changed requirements. Classifies the feedback, delegates the fix to the owning agents, adds regression tests, re-reviews only the new diff, re-runs the final check and updates the existing PR. Use after /dev-workflow has finished.
argument-hint: "<TASK-ID> <feedback text | PR number | path to a notes file>"
disable-model-invocation: true
---

# Rework (feedback loop)

Arguments: $ARGUMENTS

You are the orchestrator, as in `dev-workflow`. You never write production code or tests yourself. Use the same helper (`node .claude/scripts/wf.mjs stage|checkpoint|final-check`), the same delegation template ("Task `<TASK-ID>`. ..."), the same handoff files and the same models (task-analyst on Opus, every other agent on Sonnet).

## 0. Setup
1. Parse the TASK-ID (first token that looks like an ID) and the feedback (rest). If the feedback is a PR number or URL, read it with `gh pr view <n> --comments` and `gh pr diff <n>`; if it is a file path, read the file.
2. `docs/tasks/<TASK-ID>/` must exist. If not, tell the user to run `/dev-workflow` first and stop.
3. Check out the task's branch (`git branch --list "*/<TASK-ID>-*"`); stop and ask if the working tree is dirty with unrelated changes.
4. `command -v graphify` → run `graphify update .` so agents can navigate cheaply.
5. Read `spec.md`, `plan.md`, `handoff.md` and the latest `review.md`. `stage <TASK-ID> rework start`.

## 1. Triage
Split the feedback into numbered items and classify each:

| Class | Meaning | Owner |
|---|---|---|
| BUG | behaviour contradicts spec.md | layer owner by path (`data/`,`domain/` → api-developer; `presentation/cubit/` → logic-developer; other `presentation/` → ui-developer) |
| TWEAK | visual/text/UX change within the spec | ui-developer (or the layer owner) |
| CHANGE | new or changed requirement — the spec is now wrong | task-analyst first |
| QUESTION | no code change needed | answer it yourself |

Use `graphify query` / `graphify def` to find the owning files cheaply.
Show the user a table `# | feedback | class | owner | files`. If any item is ambiguous or contradicts the spec, ask before going on.

## 2. Spec update (only if there is a CHANGE item)
Delegate to **task-analyst**: "Task `<TASK-ID>`: requirements changed: <items>. Update spec.md (mark changed criteria as `rev <n>`) and append new plan.md items with Status `TODO` and a `Rework <n>` note. Do not touch finished items." Show the new items and **GATE: wait for approval** (skip the gate only if the user said `auto`).

## 3. Fix
Append to `plan.md` one `Rework <n>` item per BUG/TWEAK (tag + Status `TODO`) so the work is traceable. Delegate by owner, in dependency order (API → LOGIC → UI), using the standard template plus: "This is rework <n> of feedback: <items>. Change only what the feedback requires. Add or update a regression test for every BUG." Read each new `handoff.md` entry. Checkpoint per layer: `fix(<scope>): <summary> [<TASK-ID>]`.

## 4. Tests (on demand)
Do not run test-engineer or any extra test run here. The developer agents write the regression tests for their BUG fixes, and the SubagentStop hook runs only the test files they changed. Test-engineer and the changed-code check run in step 6 when the user approves, or when the user calls `/test-engineer`. Never run the full suite.

## 5. Re-review (new diff only)
Delegate to **code-reviewer**: "Task `<TASK-ID>`, rework review. Review only the commits since `<sha of the last pre-rework commit>` plus uncommitted changes, against the feedback items and spec.md." It saves `reviews/round-<N>.md` and updates `review.md`. Same loop as dev-workflow Stage 5 (at most 2 fix rounds, then ask the user).

## 6. Tests and update of the pull request
`stage <TASK-ID> pr gate "waiting for approval: test changed code + push"`. **GATE — always ask:** "Chạy test phần đã sửa rồi push lên PR?" Nothing below runs until the user says yes. On yes:
1. Delegate to **test-engineer**: scope is only the code touched by this rework (commits since the last pre-rework commit plus uncommitted files). Fix any bug it reports via the owning agent and rerun only the affected tests.
2. `node .claude/scripts/wf.mjs final-check <TASK-ID>` (analyze + only the tests of changed code, no full suite, no build; `--full` only on request). At most 2 fix attempts. If the rework touched `lib/`, `android/` or `ios/`, also run `node .claude/scripts/wf.mjs emulator <TASK-ID>` (10-minute Bash timeout) and look at the screenshots; exit 2 is an environment problem — report it, do not block.
3. Delegate to **pr-creator**: "Task `<TASK-ID>`: a PR already exists for this branch. Do not open a new one. Push the branch (never force), then add a PR comment summarising the rework (feedback item → fix), and update the PR description's test/verification section if it changed." If there is no PR yet, say so and offer `/ship`.

## Summary to the user
Feedback items and how each was resolved (fixed / not applicable / needs discussion), tests (written by developers; test-engineer and final-check only if the user approved step 6), review verdict, commits, and the PR link.
