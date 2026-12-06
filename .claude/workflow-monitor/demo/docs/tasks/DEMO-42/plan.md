# Plan — DEMO-42

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | `stamps` feature module skeleton, route `/stamps/:shopId`, DI | architect | – | no | – | DONE |
| 2 | API | `StampApi`, `StampCardDto`, `StampRepository` (get card, redeem) | api-developer | 1 | no | AC1, AC2 | DONE |
| 3 | LOGIC | `StampCardCubit` + state: load, redeem, retry | logic-developer | 2 | no | AC1–AC3 | DONE |
| 4 | UI | `StampCardPage` / `StampCardView`, stamp grid, redeem button, ARB strings | ui-developer | 3 | no | AC1–AC3 | IN PROGRESS |
| 5 | TEST | cross-layer redeem flow, error → retry | test-engineer | 2–4 | no | AC2, AC3 | TODO |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

## Interfaces agreed between layers
```dart
abstract interface class StampRepository {
  Future<Result<StampCard>> getCard(String shopId);
  Future<Result<Reward>> redeem(String shopId);
}
```
