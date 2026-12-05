# Review — feature/TASK-004-synced-playback
Round: 2

**Scope (round 2):** the ui-developer fix pass from handoff #6: `lesson_page.dart` (`_ScrollableFill`, 201 lines), `lesson_script_view.dart` (`_TopSlot` moved into the scroll view; re-scroll when `lines` changes, 176 lines), `lesson_line_tile.dart` (alpha 0.8; leading bar). I re-read the Cubit's `lines` reference handling to check the m3 assumption. Base: `main` (TASK-003 content at the `1b8841f` merge-base). Everything is still uncommitted in the working tree. Round-1 findings on data, domain and Cubit still apply and were not re-reviewed.
**Checks:** format ✅ (79 files, 0 changed) · analyze ✅ (No issues found) · tests ✅ (102 passed, 0 failed; same count as round 1, no test files changed)
- **Independent layout probe** (a scratch widget test in the session scratchpad, not committed, no source touched): it pumps the real `LessonView` with a `MockCubit<LessonState>` in the `vi` locale with a 24 dp top inset and a missing clip path. I ran 6 phases (transcribing, transcriptionFailure, noSpeech, generating with 3 lines, lessonFailure with 1 line, ready with 20 aligned lines) × 4 viewports (800×360, 640×320, 360×640, 360×800) × text scale 1.0 and 2.0. That is **48 of 48 combinations with zero `FlutterError` (no overflow)**.
- **m3 probe:** generating (20 hanzi-only lines, `activeIndex` 9) → ready (the same 20 lines with pinyin and translation) at 360×640. Before the fix, the active tile was at y=2339 after the lines grew, far below the viewport (344–640). Within about 300 ms, `ensureVisible` scrolled it back to y=333. The re-scroll works.

**Acceptance criteria:** AC1–AC16 ✅ · AC17 ⏳ (code ✅; Groq mov/m4v Q2 and the Android `.webm` picker check are still manual) · AC18–AC24 ✅ · **AC25 ⚠️ partial**: no overflow ✅, video ≤ 40% ✅, every line and the vocabulary reachable by scrolling ✅. "Active line fully visible after auto-scroll" holds at 1.0x and at 2.0x on 360×800, but at 2.0x it cannot hold in landscape or on short portrait screens (see m7). · AC26 ✅

## Round-1 fix verification

| Round-1 finding | Status | Evidence |
|---|---|---|
| 🟠 M1 overflow (landscape, 2.0x) | **Fixed** | `lesson_page.dart:155-166` wraps the loading, empty and error phases in `_ScrollableFill` (`:185-201`: `LayoutBuilder` → `SingleChildScrollView` → `ConstrainedBox(minHeight: maxHeight)` → `Center`). The inner `Center`s of `ErrorView`, `EmptyView` and `LessonLoadingView` shrink-wrap correctly under unbounded height. `lesson_script_view.dart:110-130`: `_TopSlot` is now the first child of the single scroll view. The 48-combination probe is clean. |
| 🟡 m1 contrast | **Fixed** | `lesson_line_tile.dart:47`: alpha 0.8. `#D32F2F` at 0.8 over white comes out about `#DC5959`, which is about 3.8:1. On the slightly tinted M3 card surface it is still above 3:1. Dark theme is unchanged and fine. |
| 🟡 m3 re-scroll on content growth | **Fixed** | `lesson_script_view.dart:68-71`. The `identical(lines)` test is sound. `positionChanged` uses `copyWith(activeIndex:)`, which keeps the list reference. The list is replaced only in `_runPipeline` (`generating`) and `_runLesson` (`ready`). The probe confirms it. |
| 🟡 m5 leading bar | **Fixed** | `lesson_line_tile.dart:62-80`: a `Card(clipBehavior: antiAlias)` around `IntrinsicHeight(Row([4 dp primary bar, Expanded(content)]))`. `Row` follows `Directionality`, so it is "leading" in RTL too. Tint, elevation and the "Current line" semantics are kept (NFR7 ✅). See n3 for a small side effect. |
| 🟡 m2, m4, 🟡 m6, ⚪ n1, n2 | Open by caller decision | Unchanged since round 1. m4 grew: `lesson_page.dart` is 201 lines and `lesson_script_view.dart` is 176 (guideline ~150). Track all of them in the follow-up ticket. |

## Findings (new in round 2)

### 🟡 MINOR m7: AC25 "active line fully visible" cannot hold at 2.0x in landscape or on short portrait screens (spec conflict)
**Where:** `lesson_page.dart:128-144` (stacked layout, 40% video cap), `lesson_script_view.dart:92-98` (`ensureVisible(alignment: 0.3)`)
**Problem:** I measured with realistic short lines (`你今天怎么样` / pinyin / "Hôm nay bạn thế nào?"). The script viewport and active tile heights, including the tile's 2×8 dp outer padding, were:

| Viewport | Scale | Script viewport | Active tile | Result |
|---|---|---|---|---|
| 800×360 | 1.0 | 128 | 140 | card fits; only the outer padding is clipped ✅ |
| 800×360 | 2.0 | 128 | 216 | card clipped by about 72 dp ❌ |
| 360×640 | 2.0 | 296 | 352 | card clipped by about 40 dp, mostly the bottom of the translation ❌ |
| 360×640 | 1.0 | 296 | 164 | ✅ |

With a stacked layout and FR3's 40% video cap, a 360 dp landscape screen at 2.0x has no room for one full card. This is a conflict between FR3 and AC25, not an implementation slip. The 0.35 landscape cap suggested in round 1 would not fix it either.
**Why it matters:** For users with large text in landscape, the spoken line is partly hidden until they scroll by hand. With the 0.3 alignment, a tile taller than the viewport is clipped at both the top and the bottom.
**Fix:** (a) The product owner or task-analyst records a spec deviation for AC25 at 2.0x landscape and short portrait, or schedules a landscape side-by-side layout (video start, script end) as a follow-up. (b) A cheap improvement for now: in `_scheduleScrollToActive`, use `alignment: 0` when the tile's height is greater than the viewport's height, so pinyin and hanzi stay visible and only the translation tail is cut:
```dart
final box = lineContext.findRenderObject() as RenderBox?;
final viewport = Scrollable.maybeOf(lineContext)?.context.size?.height;
final tooTall = box != null && viewport != null && box.size.height > viewport;
Scrollable.ensureVisible(lineContext, alignment: tooTall ? 0 : 0.3, ...);
```
**Owner:** task-analyst (decision) → ui-developer

### 🟡 MINOR m8: Lesson-failure banner and "Preparing translations…" strip scroll out of view during playback
**Where:** `lesson_script_view.dart:110-118`
**Problem:** The M1 fix used the shape I suggested in round 1 (option 1). It puts `_TopSlot` inside the auto-scrolling view. Once the active line is past the first one or two, `ensureVisible` scrolls the banner above the viewport. In landscape (128 dp viewport) the banner is hidden almost all the time during playback. FR10 and AC10 are met literally (the card is above the script), but the user may never notice that translations failed or that "Try again" exists.
**Why it matters:** The lesson-only retry is the main recovery path for the most common failure (network, timeout), and it becomes hard to find.
**Fix:** Pin the top slot but bound its height, so it can never cause overflow again (round-1 option 2):
```dart
LayoutBuilder(builder: (context, c) => Column(children: [
  ConstrainedBox(
    constraints: BoxConstraints(maxHeight: c.maxHeight * 0.5),
    child: SingleChildScrollView(child: _TopSlot(...)),
  ),
  Expanded(child: SingleChildScrollView(child: Column(/* lines + vocab */))),
]))
```
Alternatively, accept the current behavior and note it in the spec. Re-run the 800×360 / 2.0x lessonFailure case after the change.
**Owner:** ui-developer

### ⚪ NIT n3: Leading bar changes the content width when a line becomes active
**Where:** `lesson_line_tile.dart:70-78`
The 4 dp bar is added only when `isActive`, so the content width shrinks by 4 dp on activation. A long line can then re-wrap, and the tile height can jump. `IntrinsicHeight` also does a speculative layout on every tile, including inactive tiles that do not need it. Option: always use `Stack` + `PositionedDirectional(start: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(...))` with a constant start padding on the content. That removes both `IntrinsicHeight` and the reflow.

## Good things
- M1 was fixed with the smallest correct change. `_ScrollableFill` keeps short states centered and makes tall states scrollable. All 48 probe combinations are clean, including 640×320.
- The m3 fix uses reference identity instead of a deep list comparison, and it relies correctly on the Cubit's `copyWith` behavior. The code comment explains why.
- Handoff #6 stated exactly which findings were left open and why, and it included a reproducible verification matrix.

## Verdict: APPROVE WITH COMMENTS
The round-1 MAJOR finding M1 is fixed and independently verified. m1, m3 and m5 are fixed. There are no BLOCKER or MAJOR findings. m7 needs a product decision or a spec deviation note. m8 is a recommended small UX fix. m2, m4 and m6 and the NITs belong in the follow-up ticket. Plan item 8 (manual device pass, including Q2 mov/m4v against Groq and the Android `.webm` picker) is still required before merge.
