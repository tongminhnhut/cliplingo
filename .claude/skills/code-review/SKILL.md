---
name: code-review
description: Review method and report format — severity levels, what to check in correctness, security, performance, architecture, tests and UI, and how to write actionable findings. Use when reviewing a diff, branch, pull request or merge request.
---

# Code review

## Order of review
1. **Intent**: read the spec/ticket. Does the change do what was asked, and only that?
2. **Design**: right layer, right module, follows `project-conventions`?
3. **Correctness**: logic, edge cases, error handling, concurrency.
4. **Security & privacy**.
5. **Performance**.
6. **Tests**: do they prove the acceptance criteria and catch regressions?
7. **Readability & maintainability**.

Use the full list in [checklist.md](checklist.md).

## Severity
| Level | Meaning | Merge? |
|---|---|---|
| 🔴 BLOCKER | bug, data loss, security hole, broken build, missing acceptance criterion | no |
| 🟠 MAJOR | likely bug in edge case, architecture violation, missing tests for logic | fix before merge |
| 🟡 MINOR | maintainability, naming, small duplication | fix or ticket |
| ⚪ NIT | preference; optional | author decides |

## Writing a finding
```
### [SEVERITY] <short title>
**Where:** path/to/file.ext:L42-L57
**Problem:** what is wrong, concretely.
**Why it matters:** the user-visible or maintenance impact.
**Fix:** code or exact change.
```

## Report format
```
# Review — <branch or PR>
**Scope:** N files, +A/−D lines. Base: <branch>
**Checks:** format ✅/❌ · analyze ✅/❌ · tests ✅/❌ (x passed, y failed)
**Acceptance criteria:** AC1 ✅ · AC2 ❌ (missing error state) ...

## Findings
<findings ordered by severity>

## Good things
<1–3 specific things done well>

## Verdict: APPROVE | APPROVE WITH COMMENTS | REQUEST CHANGES
```
