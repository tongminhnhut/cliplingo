---
name: test-engineer
description: Fill test gaps and run the tests for the code changed on the current branch (this ticket only, never the whole suite).
argument-hint: "[optional: TASK-ID, --since <ref>, or a focus area]"
disable-model-invocation: true
context: fork
agent: test-engineer
background: false
---

Test only what the current branch changed compared with the default branch named in `CLAUDE.md`, including uncommitted and untracked files. Use `node .claude/scripts/wf.mjs changed-tests` to find the test files that cover the changes (pass `--since <ref>` if the user gave one).

Details from the user (may be empty): $ARGUMENTS

If a task ID is given, compare the acceptance criteria in `docs/tasks/<TASK-ID>/spec.md` with the existing tests and add only the missing cases. Run only the tests of the changed code, never the whole suite. Return gaps found, tests added, results and any bugs found.
