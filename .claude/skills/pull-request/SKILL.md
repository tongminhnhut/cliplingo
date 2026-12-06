---
name: pull-request
description: Procedure for preparing a branch and opening a draft pull request on GitHub (gh) or merge request on GitLab (glab) — host detection, pre-flight checks, commit tidy-up, description template. Use when creating or updating a PR or MR.
---

# Pull / merge request

## 1. Detect the host
```bash
git remote get-url origin
```
- Contains `github` → use `gh`. Check `gh auth status`.
- Contains `gitlab` → use `glab`. Check `glab auth status`.
- Neither, or CLI not authenticated → stop and tell the user what to install or log in to.

## 2. Pre-flight
```bash
git status --short          # must be clean except intended changes
git branch --show-current   # must NOT be the default branch
git fetch origin
git rebase origin/<default-branch>
```
- If on the default branch, create `feature/<TASK-ID>-<slug>` first.
- If the rebase has conflicts, stop and report them. Do not resolve business-logic conflicts by guessing.
- Run `dart format --set-exit-if-changed lib test`, `flutter analyze` and `node .claude/scripts/wf.mjs changed-tests --run` (only the tests of changed code; the whole suite only if the user asks). Any failure → stop.

## 3. Commits
- `/dev-workflow` already committed one Conventional Commit per stage (checkpoints). Keep them as they are; do not squash or rewrite them unless the user asks. Only commit leftovers.
- Conventional Commits: `feat(scope): ...`, `fix(scope): ...`, `test: ...`, `refactor: ...`.
- Stage files explicitly by path. Never `git add -A` without reading `git status` first.
- Do not commit `.env*`, build output, IDE files or large binaries.

## 4. Description
Fill [pr-template.md](pr-template.md) and write it to a temp file (e.g. `/tmp/pr-body.md`). Pull content from `docs/tasks/<TASK-ID>/spec.md` and the review report.

Title: `<type>(<scope>): <summary> [<TASK-ID>]`, under 72 characters.

## 5. Push and create (draft)
```bash
git push -u origin HEAD
```
GitHub:
```bash
gh pr create --draft --base <default-branch> --title "<title>" --body-file /tmp/pr-body.md
```
GitLab:
```bash
glab mr create --draft --target-branch <default-branch> --title "<title>" --description "$(cat /tmp/pr-body.md)"
```
Add reviewers/labels only if the user named them (`--reviewer`, `--label`; for glab `--reviewer`, `--label`).

## 6. Report
Return the URL, title, target branch, and checks run. Never merge, never mark ready-for-review unless asked.
