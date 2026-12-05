# Review — feature/TASK-003-vocab-definitions
Round: 2

**Scope:** Same as round 1. Tracked diff against `main` is unchanged (10 files, +187/−11). The round-2 delta is limited to two untracked files: `lib/features/lesson/data/repositories/lesson_repository_impl.dart` (M1) and `lib/features/lesson/presentation/widgets/lesson_video_player.dart` (M2, m1), plus status notes in `plan.md`/`handoff.md`. Base: `main` (`05e0222`). Everything on the branch is still uncommitted.
**Checks:** format ✅ (81 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (101 passed, 0 failed; `test/` unchanged against `main`)
**Manual device checks** (plan "Verification" 1–12, AC16/AC18/AC20): still not run by any agent (no device). They are still required before merge.

**Acceptance criteria** (from reading the code; no automated tests by user decision):
AC1 ✅ · AC2 ✅ · AC3 ✅ · AC4 ✅ · AC5 ✅ · AC6 ✅ · AC7 ✅ · AC8 ✅ · AC9 ✅ · AC10 ✅ · AC11 ✅ (fixed by M1) · AC12 ✅ · AC13 ✅ · AC14 ✅ · AC15 ✅ · AC16 ✅ (fixed by M2) · AC17 ✅ · AC18 ✅ · AC19 ✅ · AC20 ✅ by computation (no overflow on phones in portrait or landscape at 2.0x; see m4 for the reduced landscape video height; device check still outstanding) · AC21 ✅

## Round-1 findings: resolution

| ID | Status | Verification |
|---|---|---|
| M1 wrong-shape output → `UnknownFailure` | ✅ Fixed | `lesson_repository_impl.dart:94-107`. The `on Object` branch now returns `LessonGenerationFailure` for `FormatException`, `TypeError` and `CheckedFromJsonException`, and `UnknownFailure` for anything else. I traced every case: a non-map body (`LessonApi` throws `FormatException`, `lesson_api.dart:77-79`) → `FormatException` ✅. A wrong-shape envelope or lesson (generated `fromJson` uses `as` casts, and in Dart 3 a failed cast is a `TypeError`) → ✅. Invalid JSON in `content`, a non-map `content`, and 0 sentences still go through `LessonFormatException` ✅. `DioException` (including cancel) is caught first and is not affected ✅. A `TypeError` here can only come from the API call and parsing, so treating it as unusable AI output is the right scope. The `is TypeError` check does not trigger `avoid_catching_errors` (analyze is clean). `json_annotation` is a direct dependency (`pubspec.yaml:22`), so the new import is fine. Logging still records `runtimeType` and the stack trace only; no payload ✅. The comment is updated. Today `CheckedFromJsonException` cannot be thrown because the DTOs use the default `checked: false`, which handoff #7 notes. It is harmless as a guard. |
| M2 placeholder overflow | ✅ Fixed | `lesson_video_player.dart:161-187`. `Center(FittedBox(fit: BoxFit.scaleDown, Container(...)))`. `FittedBox` lays the child out unconstrained and only scales it down, so it cannot overflow the `ConstrainedBox` cap in `lesson_page.dart:64-71`. `Center` gets bounded constraints from that cap, and the width comes from the `Column`/`SafeArea`, so the layout is valid. Side effect: inside `FittedBox` the label no longer wraps, so the Vietnamese label "Không phát được video" at 2.0x (about 380 dp wide including padding) scales down slightly on a 360 dp-wide phone instead of wrapping. That is acceptable and much better than overflowing. |
| m1 scrub bar hit area | ✅ Fixed | `lesson_video_player.dart:140` now uses `Spacing.s24`, matching `ClipPlaybackControls`. The hit area is about 52 dp. See m4 for the height cost in landscape. |
| m2 file length | Open (accepted) | The file is now 190 lines. Same recommendation as round 1: fold it into the Q10 shared-player follow-up. Not blocking. |
| m3 no tests | Open (accepted by user, spec A12) | Ticket a follow-up. A mapper test plus a `_guard` mapping test would have caught M1. |
| n1, n2 | Open (optional) | Unchanged. |

## New findings (round 2)

### 🟡 MINOR m4: Taller controls (m1 fix) leave little room for the video in landscape
**Where:** `lib/features/lesson/presentation/widgets/lesson_video_player.dart:99-111, 134-151` together with `lesson_page.dart:64-71` (`kLessonVideoMaxHeightFraction = 0.4`)
**Problem:** With `Spacing.s24` padding, the stacked controls column is now about 4 + 48 (scrub bar) + 48 (`IconButton`) ≈ 100 dp, up from about 68 dp. The whole player is capped at 40% of the screen height. On a typical phone in landscape (height ≈ 390 dp → cap ≈ 156 dp), the `Expanded` video area shrinks from about 88 dp to about 56 dp. Nothing overflows on any phone in portrait or landscape. However, the cap reaches the controls height when the window is about 250 dp tall (before this change it was about 170 dp). A very short window, such as Android split-screen, would overflow the controls `Column` by a few dp.
**Why it matters:** In landscape the video gets very small. This is a UX regression from the m1 fix, not an AC failure. The split-screen overflow is an edge case outside AC20 ("portrait or landscape").
**Fix (optional, recommended with the Q10 shared-player follow-up):** Put the controls in one row so they take about 48 dp and keep the large scrub target:
```dart
Row(
  children: [
    IconButton(/* play/pause, unchanged */),
    Expanded(
      child: VideoProgressIndicator(
        controller,
        allowScrubbing: true,
        padding: const EdgeInsets.symmetric(vertical: Spacing.s16),
      ),
    ),
  ],
)
```
If you keep the current layout, check landscape by hand during plan Verification #10.
**Owner:** ui-developer

## Regression check
- The tracked-file diff against `main` matches round 1 byte for byte (+187/−11), so the router, DI, failures, ARB and transcript entry are unchanged.
- The only code changes in this round are the two hunks listed above. Neither changes a public signature, the Cubit contract or `LessonState`.
- Security/privacy is unchanged from round 1: the key is in a per-request header only, and no transcript, content or key is logged. The new log line still logs only `runtimeType` and the stack trace.

## Good things
- Both MAJOR fixes are minimal, local, and match the suggested fixes exactly. Neither agent widened the scope.
- Handoff #7 correctly notes that `CheckedFromJsonException` is not reachable with `checked: false`, and explains why `lesson_api.dart` needed no change. That is accurate and saves the next reader time.

## Verdict: APPROVE WITH COMMENTS
No BLOCKER or MAJOR findings remain. m4 is new and non-blocking. m2 and m3 stay accepted (ticket them with the Q10 follow-up). Before merge, run the manual device checks from plan "Verification" (#1–#12), especially #4 (video unavailable) and #10 (landscape + text scale 2.0).
