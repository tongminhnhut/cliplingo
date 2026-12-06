---
name: dev-ship
description: Run checks, tidy commits, push the current branch and open a draft pull request (GitHub) or merge request (GitLab).
argument-hint: "[optional: TASK-ID, reviewers, labels]"
disable-model-invocation: true
context: fork
agent: pr-creator
background: false
---

Prepare the current branch and open a draft PR/MR following the `pull-request` skill.

Details from the user (may be empty): $ARGUMENTS

Return the URL, title, target branch and the checks you ran.
