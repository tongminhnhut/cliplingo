---
name: handoff-protocol
description: How agents in the development pipeline pass work to each other through docs/tasks/TASK-ID/handoff.md and the status column of plan.md — what to read before starting, what to append when finishing, and how to report blockers. Preloaded by every pipeline agent.
user-invocable: false
---

# Handoff protocol

Subagents cannot see each other's conversations. They share state through files in `docs/tasks/<TASK-ID>/`:

| File | Owner | Purpose |
|---|---|---|
| `spec.md` | task-analyst | what to build; acceptance criteria |
| `plan.md` | task-analyst writes; every agent updates the **Status** column of its own items | ordered work items |
| `handoff.md` | append-only, every agent | what each agent did and what the next agent needs |
| `review.md` | code-reviewer | latest review report |

## When you start
1. Find the TASK-ID in your prompt. If there is none, ask the caller for it and stop.
2. Read `spec.md`, `plan.md` and the **whole** `handoff.md` (create it with a `# Handoff — <TASK-ID>` heading if it does not exist).
3. Use the contracts other agents left (repository signatures, Cubit API, State fields). Do not re-derive them from code if a contract exists; if code and contract disagree, trust the code and note the mismatch.
4. Set your plan items' Status to `IN PROGRESS`.
5. If your prompt says you run in parallel with another agent, do not edit the shared registration files (`lib/app/di.dart`, `lib/app/router.dart`, `lib/l10n/arb/*.arb`, `pubspec.yaml`). List the exact registrations, routes, ARB keys or packages you need under **Notes** instead; the orchestrator has one agent apply them afterwards.

## When you finish
1. Set each of your plan items' Status to `DONE`, `PARTIAL` or `BLOCKED`.
2. Append exactly one entry to `handoff.md` — never edit or delete earlier entries:

```markdown
## <n>. <agent-name> — <YYYY-MM-DD HH:MM>
**Status:** DONE | PARTIAL | BLOCKED
**Plan items:** #2, #3
**Files changed:**
- lib/features/orders/presentation/cubit/orders_cubit.dart (new)
**Contracts for the next agent:**
```dart
// exact signatures / State fields others must use
Future<void> load();
Future<void> loadMore();
// OrdersState: status, orders, isLoadingMore, hasReachedMax, failure (snackbar when status == success)
```
**Checks:** `flutter analyze` ✅ · `flutter test test/features/orders/...` ✅ 12 passed
**Notes for <next agent>:** ...
**Blockers / questions:** none | <what is missing and who must answer>
```

3. Your final message to the caller is a 3–6 line summary plus the entry number you appended. The caller reads `handoff.md` for details, so keep the message short.

## Blockers
If you cannot continue without a decision (missing API contract, conflicting requirement, failing test you must not change), stop, mark the item `BLOCKED`, write the question under **Blockers / questions**, and return. Do not guess around a blocker.
