# Handoff — DEMO-42

## 1. task-analyst — 2026-12-05 09:02
**Status:** DONE
**Plan items:** –
**Files changed:**
- docs/tasks/DEMO-42/spec.md (new)
- docs/tasks/DEMO-42/plan.md (new)
**Contracts for the next agent:**
```dart
// see plan.md "Interfaces agreed between layers"
```
**Checks:** n/a
**Notes for architect:** new feature module `stamps`; route takes `shopId`.
**Blockers / questions:** none

## 2. architect — 2026-12-05 09:12
**Status:** DONE
**Plan items:** #1
**Files changed:**
- lib/features/stamps/README.md (new)
- lib/features/stamps/domain/repositories/stamp_repository.dart (new)
- lib/app/router.dart
- lib/app/di.dart
**Contracts for the next agent:**
```dart
GoRoute(path: '/stamps/:shopId', name: 'stampCard')
abstract interface class StampRepository { /* empty, see plan */ }
```
**Checks:** `flutter analyze` ✅ · `flutter test` ✅ 3 passed
**Notes for api-developer:** implement the interface in `data/`, register as lazy singleton.
**Blockers / questions:** none

## 3. api-developer — 2026-12-05 09:19
**Status:** DONE
**Plan items:** #2
**Files changed:**
- lib/features/stamps/data/datasources/stamp_api.dart (new)
- lib/features/stamps/data/models/stamp_card_dto.dart (new)
- lib/features/stamps/data/repositories/stamp_repository_impl.dart (new)
- test/features/stamps/data/stamp_repository_impl_test.dart (new)
**Contracts for the next agent:**
```dart
Future<Result<StampCard>> getCard(String shopId);
Future<Result<Reward>> redeem(String shopId);
// StampCard(collected: int, required: int, shopName: String)
```
**Checks:** `flutter analyze` ✅ · `flutter test test/features/stamps/data` ✅ 11 passed
**Notes for logic-developer:** `redeem` returns `ConflictFailure` when the card is not full.
**Blockers / questions:** none

## 4. logic-developer — 2026-12-05 09:26
**Status:** DONE
**Plan items:** #3
**Files changed:**
- lib/features/stamps/presentation/cubit/stamp_card_cubit.dart (new)
- lib/features/stamps/presentation/cubit/stamp_card_state.dart (new)
- test/features/stamps/presentation/cubit/stamp_card_cubit_test.dart (new)
**Contracts for the next agent:**
```dart
Future<void> load(String shopId);
Future<void> redeem();
Future<void> retry();
// StampCardState: status (initial|loading|success|failure), card, redeemStatus,
// failure (snackbar when redeemStatus == failure), reward (dialog when redeemStatus == success)
```
**Checks:** `flutter analyze` ✅ · `flutter test test/features/stamps/presentation/cubit` ✅ 14 passed (quality gate bounced once: missing `isClosed` guard)
**Notes for ui-developer:** show Redeem only when `card.collected >= card.required`.
**Blockers / questions:** none
