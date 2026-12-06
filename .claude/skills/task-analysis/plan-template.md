# Plan — <TASK-ID>

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | API | ... | api-developer | – | yes (with 3) | AC1 | TODO |
| 2 | LOGIC | ... | logic-developer | 1 | no | AC1, AC2 | TODO |
| 3 | UI | ... | ui-developer | 2 (interface only) | yes | AC1 | TODO |
| 4 | TEST | ... | test-engineer | 1–3 | no | all | TODO |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

## Interfaces agreed between layers
```
<function / type signatures that API, LOGIC and UI agree on before parallel work>
```

## Risks
| Risk | Impact | Mitigation |
|---|---|---|

## Verification
- Commands to run: `dart format --set-exit-if-changed lib test`, `flutter analyze`, `node .claude/scripts/wf.mjs changed-tests --run`
- Manual checks: ...
