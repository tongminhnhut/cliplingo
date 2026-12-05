# Review — feature/TASK-005-ui-redesign
Round: 1

**Scope:** 78 files, +4820/−292 lines vs `main` (about 2,400 of those lines are `.claude/` tooling, see the "Unrelated tooling" MINOR). App code: ~45 files in `lib/`, 2 test files (reference fixes only). Base: `main`
**Checks:** format ✅ (96 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (102 passed, 0 failed) · AC1 grep for `0xFF3F51B5|0xFFD32F2F|0xFFEF9A9A` in `lib/` ✅ empty · Flutter 3.41.4
**Acceptance criteria:** AC1 ✅ (primary tuned to `#984536`, documented in ADR-0006) · AC2 ✅ · AC3 ✅ for every pair in the ADR table (recomputed, see below), one pair missing from the table fails (m1) · AC4 ✅ by code review (1 `BackdropFilter` per screen; profile check is item 12) · AC5 ✅ · AC6 ✅ · AC7 ❌ (landscape at text scale 2.0, M2) · AC8 ✅ (code review) · AC9 ✅ · AC10 ✅ · AC11 ✅ · AC12 ✅ · AC13 ✅ · AC14 ✅ · AC15 ✅ · AC16 ✅ · AC17 ✅ · AC18 ✅ · AC19 ✅ · AC20 ✅ · AC21 ❌ (B1, and M1 under reduced motion) · AC22 ⚠️ (m2) · AC23 ✅ · AC24 ✅ (`seekTo` → `_updatePosition` → `positionChanged`) · AC25 ✅ (verify n6 on device) · AC26 ✅

### Contrast check (ADR-0006 vs. the colors in code)
I recomputed every ADR row from the hex values in `app_palette.dart` / `glass_tokens.dart` with the WCAG 2.1 formula. The composites are right too: white @ 0x99 over `#EEDFD3` = `#F8F2ED`, and `#2A201D` @ 0x99 over `#1F1715` = `#261C1A`. The glow composites are `#EBD6C9` and `#2C1E1B`. All the light and dark ratios match to 2 decimals. The one exception is dark `onSurface` on glass: the ADR says 13.04, the real value is 13.58, so the ADR is the conservative side. The tuned values do what the ADR claims: `#984536` on `primaryContainer` is 4.62, and `#E8A595` on `#6E2E22` is 4.93. The old `#9E4A3A` gave 4.28 and `#7A3426` gave 4.37. The double-tap scrim (white on 60% black over white) is 5.74. Inactive hanzi (accent @ 0.8) is 3.89 on light glass and 5.69 on dark glass, and it is large bold text, so it passes. One pair is **not** in the table and fails: see m1.

### Blur budget
`BackdropFilter` exists only in `GlassSurface`. The screens that use one are Home (`GlassBottomBar`), Import (the `ClipPlaybackControls` bar) and Lesson (the `_LessonPlaybackControls` bar), one each. Script lines, vocab, the info card, the failure banner and Home day sections all use `GlassCard` with no blur. None of the blurred surfaces overlaps the video texture. This is well within the ~3 budget.

## Findings

### 🔴 BLOCKER — Double-tap layer sits inside the `FittedBox`: the indicator is scaled down to a few pixels and the tap zones are not the frame halves
**Where:** `lib/core/widgets/video/fixed_aspect_video_frame.dart:L44-L52`. Callers: `lib/features/clip_import/presentation/widgets/clip_preview_player.dart:L129-L138` and `lib/features/lesson/presentation/widgets/lesson_video_player.dart:L63-L72`
**Problem:** Both players pass `DoubleTapSeekLayer(child: VideoPlayer(...))` as the frame's `child`. `FixedAspectVideoFrame` puts `child` inside `FittedBox → SizedBox(videoSize.width, videoSize.height)`. `VideoPlayerValue.size` is the video size in **pixels** (for example 1920×1080 or 1080×1920). So the whole layer, including the 600 ms indicator, is laid out at 1920×1080 logical px and then painted scaled by `frameWidth / 1920`:
- A 1080p landscape clip in a 390 dp frame is scaled by about 0.2. The indicator (about 80 dp, 14 sp text) is drawn about 16 dp tall with text about 3 dp high.
- A 1080×1920 portrait clip in a 219 dp-tall frame is scaled by about 0.11, so the indicator is about 9 dp and unreadable.
- For a portrait clip, the "left/right halves" are the halves of the narrow pillarboxed picture (about 32% of the frame width). Double-taps on the side bars do nothing, while FR13 says "left/right half of the video frame".

**Why it matters:** AC21 fails on both screens: the user effectively gets no "+10s"/"−10s" feedback. On portrait clips, which are the common case for Chinese short clips, most of the frame ignores the gesture. No test catches this.
**Fix:** Keep the overlay out of the `FittedBox`. Add an `overlay` slot to `FixedAspectVideoFrame`, laid out at the frame's real size and clipped with the same radius:
```dart
// FixedAspectVideoFrame
final Widget? overlay;
...
child: ColoredBox(
  color: glass.videoBackdrop,
  child: Stack(
    fit: StackFit.expand,
    children: [
      if (hasVideoSize) FittedBox(child: SizedBox.fromSize(size: videoSize, child: child)) else child,
      if (overlay case final overlay?) overlay,
    ],
  ),
),
```
Callers then use `FixedAspectVideoFrame(videoSize: value.size, overlay: DoubleTapSeekLayer(onSeek: ..., child: const SizedBox.expand()), child: VideoPlayer(controller))`. Update the `DoubleTapSeekLayer` doc ("wrap just the `FixedAspectVideoFrame`") to match.

### 🟠 MAJOR — With "reduce motion" on, the double-tap indicator is never shown
**Where:** `lib/core/widgets/video/double_tap_seek_layer.dart:L62-L71`
**Problem:** `hideAfter = disableAnimations ? Duration.zero : 600ms`. A `Timer(Duration.zero)` normally fires before the next vsync, so `_indicatorSide` is set back to `null` before the "visible" frame is ever painted.
**Why it matters:** FR13 and NFR5 say the indicator "appears and disappears **without animation**" under `disableAnimations`. It should not vanish. Users with reduced motion, often the same users who rely on accessibility settings, get no feedback that the seek happened.
**Fix:** Always hold the indicator for 600 ms and only drop the fade: `_hideTimer = Timer(const Duration(milliseconds: 600), ...)`. Keep `AnimatedOpacity(duration: disableAnimations ? Duration.zero : 200ms)` as it is.

### 🟠 MAJOR — Home empty state is centered over the area behind the pinned bar (hidden or overflowing in landscape at text scale 2.0)
**Where:** `lib/features/home/presentation/pages/home_page.dart:L52-L61`, `lib/features/home/presentation/widgets/home_empty.dart`, `lib/core/widgets/empty_view.dart:L28-L58`
**Problem:** `extendBody: true` makes the body run under `HomeChooseClipBar`, and the body's `SafeArea(bottom: false)` ignores the bar's height. Only `_HomeDayList` adds `MediaQuery.paddingOf(context).bottom`. `HomeEmpty` (a non-scrolling, centered `Column`) is centered over the full body height. At text scale 2.0 in landscape (for example 412 dp tall: body ≈ 332 dp, bar ≈ 76 dp, content ≈ 256 dp), the lower ~38 dp of the content, which is most of the second message line, ends up behind the blurred bar. On shorter viewports (small phones, split screen) the `Column` is taller than the body and throws a `RenderFlex overflowed` error, because `EmptyView` cannot scroll.
**Why it matters:** AC7 explicitly requires "above the pinned button, with no overflow at text scale 2.0 in portrait and landscape". NFR4 says the bar "never covers content". This empty state is the only thing Home shows in this task.
**Fix:** In `HomeView`, pad the empty state by the bar height and let it scroll when it does not fit:
```dart
body: SafeArea(
  bottom: false,
  child: days.isEmpty
      ? Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: const HomeEmpty(),
        )
      : _HomeDayList(days: days),
),
```
Then make `HomeEmpty` (or `EmptyView`) scroll-safe: `LayoutBuilder` → `SingleChildScrollView` → `ConstrainedBox(minHeight: constraints.maxHeight)` → `Center(...)`.

### 🟡 MINOR — Dark theme: "Try again" on the lesson failure banner is 4.45:1 (below AA), and the pair is missing from ADR-0006
**Where:** `lib/features/lesson/presentation/widgets/lesson_failure_banner.dart:L44-L48`
**Problem:** The banner's `GlassCard` is tinted with `errorContainer` (dark `#8C1D18`). The `TextButton` label keeps the theme default `primary` (`#E8A595`), which gives **4.45:1**. `labelLarge` (14 sp, w500) is normal-size text, so it needs 4.5:1. The light theme passes (5.10).
**Why it matters:** NFR1 says "all text meets AA". AC3 only checks the table, and this pair is not in the table.
**Fix:** Use `TextButton(style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onErrorContainer), ...)`. That gives 7.17 dark and 12.77 light. The architect adds the `primary`/`onErrorContainer` on `errorContainer` rows to ADR-0006.

### 🟡 MINOR — Rapid seeks can read a stale position and fail to compound
**Where:** `lib/core/widgets/video/video_seek.dart:L25-L34`
**Problem:** `seekBy` computes the target from `controller.value.position`. `VideoPlayerController.seekTo` (video_player 2.11.1, L797-L808) only updates `value.position` **after** the platform seek completes. On iOS, AVPlayer exact seeks can take a noticeable time. A second button tap or double-tap inside that window computes the same target again, so two taps give +10 s instead of +20 s.
**Why it matters:** AC22 (repeated double-tap → 0:40) and FR14 ("each double-tap adds another ±10 s from the latest position") can fail intermittently on device. This is hard to spot in the manual pass.
**Fix:** Track the last requested target per controller and seek from it while a seek is in flight. For example, a small `Expando<Duration>` keyed by controller in `video_seek.dart`: set it before `await seekTo`, clear it after (only if unchanged), and use `pending ?? value.position` as the base. Keep `clampSeekTarget` pure.

### 🟡 MINOR — A quick double tap on "Choose a clip" pushes `/clip` twice and opens two pickers
**Where:** `lib/features/home/presentation/pages/home_page.dart:L20-L25`
**Problem:** `onChooseClip: () => context.push(AppRoutes.importClip)` has no re-entry guard. Two quick taps push two `ClipImportPage(autoPick: true)` routes. Each calls `pickClip()`, and `file_picker` rejects the second concurrent request. The top route then shows `ErrorView`, and the bottom one receives the real pick.
**Why it matters:** The user lands on an error screen with their picked clip hidden underneath it.
**Fix:** Make `HomePage` stateful with a `_opening` flag: return early if it is set, set it, `await context.push(...)`, then clear it if still mounted.

### 🟡 MINOR — `formatDayHeader` mislabels days across DST changes
**Where:** `lib/features/home/presentation/widgets/home_day_section.dart:L11-L21`
**Problem:** `today.difference(target).inDays` on **local** midnights gives 0 for "yesterday" on a 23-hour DST day (so it shows "Today"), and 1 for two days ago on a 25-hour day.
**Why it matters:** This code is not reached in production yet (FR7), but TASK-006 will rely on it as-is.
**Fix:** Compare calendar dates in UTC: `DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(day.year, day.month, day.day)).inDays`.

### 🟡 MINOR — Lesson video area always takes the full 40%, so the smaller 16:9 frame does not free space for the script
**Where:** `lib/features/lesson/presentation/widgets/lesson_video_player.dart:L58-L76`
**Problem:** The player's `Column` (default `MainAxisSize.max`) with `Expanded → Center → FixedAspectVideoFrame` always fills the `ConstrainedBox(maxHeight: 40%)`. On a 390×844 phone, the area is about 337 dp, but the frame is 219 dp and the controls about 52 dp, which leaves about 66 dp of empty space around the frame.
**Why it matters:** Spec A4 says the smaller frame "leaves more room for the script". In practice the space is wasted.
**Fix:** Use `Column(mainAxisSize: MainAxisSize.min)` with `Flexible` instead of `Expanded`, and use `Center(heightFactor: 1, ...)` in `FixedAspectVideoFrame` so the frame shrink-wraps vertically. The 40% cap still applies.

### 🟡 MINOR — Unrelated tooling bundled into TASK-005 commits
**Where:** `.claude/**` (agents, hooks, `settings.json` with 8 new hook events and new allow rules, the `workflow-monitor/server.mjs` 737-line server, `index.html`, demo seed), `scripts/ai-pipeline.sh`, `README_CLAUDE_CODE.md`, `.gitignore`
**Problem:** About 2,400 lines of agent-kit and workflow-monitor changes are part of `feat(...)[TASK-005]` commits. None of them is in the spec.
**Why it matters:** This makes the PR hard to review and revert. Permission and hook changes deserve their own review.
**Fix:** Move them into a separate `chore:` commit or PR before merging. They were not reviewed here.

### ⚪ NIT — `ClipRRect` on every script tile
**Where:** `lib/features/lesson/presentation/widgets/lesson_line_tile.dart:L62-L77`
`ClipRRect` + `IntrinsicHeight` only matter for the active line's leading bar. Applying them to all of the up to 80 non-lazy tiles adds clip work on every scroll frame. Wrap them only when `isActive`.

### ⚪ NIT — Shadow shows through translucent glass
**Where:** `lib/core/widgets/glass/glass_card.dart:L44-L51`, `glass_surface.dart:L46-L47`
The `BoxShadow` is painted under the whole rect, so it shows through the 60% tint. In dark mode that is 40% black, which muddies cards. Consider a lighter dark shadow, or accept it as part of the look.

### ⚪ NIT — Semantics double label on seek buttons
**Where:** `lib/core/widgets/video/seek_buttons.dart:L49-L62`
`IconButton(tooltip:)` already exposes the label. The outer `Semantics(button, label)` may make TalkBack/VoiceOver read it twice. The play/pause button follows the same existing pattern. Check this in item 12. If it does double, drop the outer `Semantics`.

### ⚪ NIT — Widget file length
`double_tap_seek_layer.dart` (184 lines) and `clip_import_page.dart` (154 lines) exceed the ~150-line guideline. `_SeekIndicator` could move to its own file.

### ⚪ NIT — ADR-0006 small inaccuracies
In the dark table, `onSurface` on glass reads 13.04; the actual value is 13.58. The first "Consequences" bullet still says `lesson_colors.dart` "stays until plan item #7", but the file is now deleted.

### ⚪ NIT — No unit tests for `clampSeekTarget` / `formatDayHeader`
Both are pure functions, and tests were skipped by explicit user instruction (Q6). Worth adding in TASK-006.

## Verified (no issue)
- **`clampSeekTarget`:** `≤ 0 → 0`, `≥ duration → duration`, `duration == 0 → 0`. A position slightly past the duration also clamps correctly. AC20 holds. `seekBy` is a no-op before init.
- **Letterbox math:** `Center → [ConstrainedBox(maxHeight)] → AspectRatio(16/9)` gives width = content width, and when the height cap binds, height = cap and width = cap × 16/9. `FittedBox(BoxFit.contain)` over `SizedBox(videoSize)` fits the picture without distortion or cropping in both directions. `Size.zero` falls back safely.
- **Gestures:** No single-tap action exists on the video, so there is no play/pause conflict. The scrub bar and buttons are outside the double-tap layer. A vertical scroll on Import beats the double-tap recognizer past the touch slop.
- **Auto-pick:** `pickClip()` emits `picking` synchronously in `initState`, so the listener's initial `previous` is `picking` and only the first `picking → initial (clip == null)` pops. A failure leaves `ErrorView` (AC11). A later retry or cancel never pops (flag cleared). The `confirmed` flow and keys are unchanged. Router tests building the real picker resolve to `UnknownFailure` without throwing.

## Good things
- `clampSeekTarget` / `seekBy` are small, pure and correct, and live in `core/` so both features share them without importing each other.
- The ADR-0006 contrast table is accurate to two decimals against the actual code. Tuning `#984536` / `#6E2E22` to pass 4.5:1 on the active line, instead of relying on the large-text exception, was the right call.
- The blur budget is respected with one grouped `BackdropFilter` per screen, a clean `GlassCard` / `GlassSurface` split, and a high-contrast opaque fallback in one place (`GlassFill`).

## Verdict: REQUEST CHANGES
1 BLOCKER (B1: double-tap overlay inside the `FittedBox`) and 2 MAJOR (M1: indicator never shown under reduced motion; M2: Home empty state under the pinned bar) must be fixed. All are in ui-developer–owned widget code and are small changes.

---

# Review — feature/TASK-005-ui-redesign (round 2)
Round: 2

**Scope:** Branch = 2 commits on `main`: `f3581df chore: install flutter-claude-kit tooling` (`.claude/**` only) and `52f9cdb fix(ui): … [TASK-005]` (52 files, +2751/−277). This round reviews the round-1 fixes from handoff entry #8 (`fixed_aspect_video_frame.dart`, `double_tap_seek_layer.dart`, `video_seek.dart`, `empty_view.dart`, `home_page.dart`, `lesson_failure_banner.dart`, both players, ADR-0006) and checks for regressions. Working tree is clean. Base: `main`
**Checks:** format ✅ (96 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (102 passed, 0 failed) · AC1 grep ✅ empty · Flutter 3.41.4
**Acceptance criteria (changed since round 1):** AC21 ✅ (B1 + M1 fixed) · AC22 ✅ (m2 fixed) · NFR1 ✅ (m1 fixed) · AC7 ❌ (M2 still open in landscape at text scale 2.0, see below). The rest are unchanged from round 1.

## Round-1 fix verification
| ID | Status | Notes |
|---|---|---|
| B1 | ✅ fixed | `FixedAspectVideoFrame` now has a `Stack(fit: StackFit.expand)` inside the clipped `ColoredBox`. The fitted video goes underneath and `?overlay` sits on top at the frame's real size. Both players pass `DoubleTapSeekLayer(child: SizedBox.expand())` as `overlay` and plain `VideoPlayer` as `child`. The `FittedBox` still gets tight frame constraints, so the letterbox and pillarbox math is unchanged. The tap halves now cover the whole 16:9 frame, and the indicator renders at 1:1 scale. The fallback when `videoSize` is zero is still safe. |
| M1 | ✅ fixed | The hide timer is always 600 ms. Only the `AnimatedOpacity` duration drops to zero under `disableAnimations`. |
| M2 | ❌ **not fixed** | `EmptyView` now scrolls, so the `RenderFlex` overflow is gone. But the bottom padding reads the wrong `MediaQuery`. See M2-r2. |
| m1 | ✅ fixed | `TextButton.styleFrom(foregroundColor: onErrorContainer)`. I recomputed 7.17 for dark and 12.77 for light. The ADR-0006 rows are added, and the 13.04 → 13.58 correction is in. |
| m2 | ✅ fixed | The `Expando<Duration>` pending target is set before `seekTo` and cleared in `finally` only if it is unchanged. Rapid seeks now compound. `clampSeekTarget` stays pure. Edge case: two in-flight seeks that clamp to the same target (both at `duration`) clear the pending value early. By then the first `seekTo` has already updated `value.position` to that same target, so the result is still correct. |
| m6 | ⚠️ partial | `.claude/**` is now in its own `chore:` commit, and `52f9cdb` touches no `.claude/` path ✅. Other kit files are still in the TASK-005 commit. See m6-r2. |
| m3, m4, m5 | open (deferred) | The ui-developer deferred these on purpose. They are still MINOR and are not re-listed. Ticket them or fold them into TASK-006. |

## Findings

### 🟠 MAJOR (M2-r2) — Home empty-state bottom padding reads the `MediaQuery` above the `Scaffold`, so it ignores the pinned bar's height
**Where:** `lib/features/home/presentation/pages/home_page.dart:L54-L67`
**Problem:** `MediaQuery.paddingOf(context)` is called in `HomeView.build`, and that `context` is **above** the `Scaffold`. The `extendBody` adjustment (`bottom = max(padding.bottom, bottomWidgetsHeight)`) is applied by a `MediaQuery` that the `Scaffold`'s `_BodyBuilder` inserts **inside** the body subtree (`flutter/lib/src/material/scaffold.dart` L967-L982). Only the body's descendants can see it. So the `Padding` gets the raw system inset: about 34 dp on an iPhone in portrait, and often 0 in landscape. It does not get the bar height (about 76–90 dp, which already includes that inset). `_HomeDayList` works because it reads `MediaQuery` from its own `build`, which is inside the body. The comment "matching `_HomeDayList`" is therefore wrong. My round-1 fix snippet had this same flaw, so the mistake is partly mine.
**Why it matters:** The case from round 1 still fails: landscape at text scale 2.0 (body ≈ 332 dp, content ≈ 256 dp, bar ≈ 76 dp, padding ≈ 0). The content is centered over the full body, so about 38 dp of the message sits behind the blurred bar. Because the content is shorter than `minHeight`, the scroll view has no extent, and the user cannot scroll it into view. This fails AC7 ("above the pinned button … landscape") and NFR4. In portrait, the empty state is also centered about 20–40 dp too low.
**Fix:** Read `MediaQuery` from a context inside the body. Extract a small widget (this also follows the "widgets over helpers" rule):
```dart
child: days.isEmpty ? const _HomeEmptyBody() : _HomeDayList(days: days),
...
class _HomeEmptyBody extends StatelessWidget {
  const _HomeEmptyBody();

  @override
  Widget build(BuildContext context) {
    // Inside the Scaffold body: paddingOf().bottom == pinned bar height.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: const HomeEmpty(),
    );
  }
}
```
(A `Builder` around the `Padding` also works.) Fix the comment the same way. Owner: **ui-developer**.

### 🟡 MINOR (m6-r2) — Kit changes and history shape still mixed into the TASK-005 commit
**Where:** commit `52f9cdb`: `.gitignore` (L59-L71, "# flutter-claude-kit" block), `README_CLAUDE_CODE.md` (workflow-monitor, FVM and installer docs), `scripts/ai-pipeline.sh`
**Problem:** The `.claude/**` split is done, but these three files belong to the same kit install and are not in the spec. Also, the whole TASK-005 feature (theme, glass widgets, Home, routes, both screens, ADR-0006, task docs) now sits in one commit titled `fix(ui): double-tap overlay, … seek compounding`. That title describes only the round-1 fixes.
**Why it matters:** `git log` and blame will describe the redesign as a small fix, and the kit changes still cannot be reverted on their own.
**Fix:** Move the three files' hunks into the `chore: install flutter-claude-kit tooling` commit. Retitle the TASK-005 commit to `feat(ui): glass redesign, Home screen, 16:9 frame and ±10s seek [TASK-005]`, or split it into feat + fix commits. If the PR is squash-merged, setting the PR title this way is enough. Owner: **pr-creator / orchestrator**.

### ⚪ NIT — Lesson no-speech state now nests two scroll views
**Where:** `lib/features/lesson/presentation/pages/lesson_page.dart:L162-L164` + `lib/core/widgets/empty_view.dart:L31-L73`
`_ScrollableFill` already wraps `EmptyView` in `LayoutBuilder → SingleChildScrollView → ConstrainedBox(minHeight)`. `EmptyView` now does the same inside it, with unbounded height, so the inner viewport just shrink-wraps. This works and the tests pass. Still, `_ScrollableFill` is now redundant for `EmptyView` (it is still needed for `LoadingView`/`ErrorView`). Optional cleanup.

## Regressions checked (none found)
- `EmptyView` under unbounded height (inside `_ScrollableFill`): `SingleChildScrollView` shrink-wraps instead of asserting, and `availableHeight` falls back to 0. Import's `ClipImportEmpty` gets bounded constraints and centers as before. The `actionButtonKey` is unchanged.
- The `DoubleTapSeekLayer` overlay sits above `VideoPlayer` only. The controls and scrub bar are still outside the frame (R6). `enabled` is not passed by the callers, but both players only build the frame once `isInitialized`, so AC23 still holds.
- The full suite (102) passes, including `clip_import_flow_test` landscape no-overflow and `clip_preview_player_test`.

## Good things
- The `overlay` slot is the right abstraction. It is documented on both the frame and the layer, so the round-1 mistake is hard to repeat.
- The `Expando`-based pending target fixes compounding without adding state to either feature, and the guarded clear in `finally` is correct.
- ADR-0006 is updated in step with the code: the new `errorContainer` rows and the corrected 13.58 value.

## Verdict: REQUEST CHANGES
B1, M1, m1 and m2 are correctly fixed, and nothing regressed. One MAJOR is still open. **M2-r2:** the Home empty-state padding reads `MediaQuery` from outside the `Scaffold` body, so it still sits under the pinned bar in landscape at text scale 2.0 (AC7). The fix is a few lines (extract `_HomeEmptyBody`). With that fixed, this becomes APPROVE WITH COMMENTS. m6-r2 is the pr-creator's job at commit/PR time.

---

# Review — feature/TASK-005-ui-redesign (round 3, final)
Round: 3

**Scope:** 3 commits on `main`: `06db506 chore: install flutter-claude-kit tooling`, `e99e0c5 feat(ui): liquid-glass design system, 16:9 video frame, seek controls, Home screen [TASK-005]`, `d71ca21 fix(ui): read MediaQuery from inside Scaffold body for Home empty-state padding [TASK-005]`. Total vs `main`: 79 files, +5190/−309. This round reviews `d71ca21` (`home_page.dart`, +28/−14) and the commit split. The working tree is clean. Base: `main`
**Checks:** format ✅ (96 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (102 passed, 0 failed) · AC1 grep ✅ empty · Flutter 3.41.4
**Acceptance criteria (changed since round 2):** AC7 ✅ · NFR4 ✅. All other ACs are unchanged from round 2 (✅). AC4/AC25 device checks are still pending in plan item 12 (manual, test-engineer).

## Round-2 fix verification
| ID | Status | Notes |
|---|---|---|
| M2-r2 | ✅ fixed | The empty branch is now `const _HomeEmptyBody()`, a private `StatelessWidget` placed under `Scaffold.body → SafeArea(bottom: false)`. Its `build` context is inside the body subtree, so `MediaQuery.paddingOf(context).bottom` sees the `extendBody` value (`max(systemInset, bar height)`). `SafeArea(bottom: false)` calls `removePadding(removeBottom: false)`, so it keeps that bottom value. `_HomeDayList` relies on the same path. The padding wraps the scroll-safe `EmptyView`, so the content is centered in the area above the bar and scrolls if it does not fit. Handoff #10 measured this at text scale 2.0: portrait message bottom 662 < bar top 772, landscape 336 < 340. That matches what the code should do. The misleading "matching `_HomeDayList`" comment is gone. The new doc comment explains why the widget must stay inside the body, so this regression is unlikely to come back. `HomeView`'s public API and keys are unchanged. |
| m6-r2 | ✅ resolved | `git log main.. -- .claude .gitignore README_CLAUDE_CODE.md scripts/ai-pipeline.sh` returns only `06db506` (the `chore:` commit). `git show --stat` for `e99e0c5` and `d71ca21` lists no `.claude/` path and none of those three files. The feature commit now has a `feat(ui):` title that describes the redesign, and the fix commit is a separate `fix(ui):`. |
| m3, m4, m5 | open (deferred) | These are deferred to TASK-006 on purpose, as in round 2. They are MINOR and do not block merge. |

## Findings
No new BLOCKER, MAJOR or MINOR findings. The round-3 diff is limited to `home_page.dart` and task docs, and I found nothing that regressed.

### ⚪ NIT — No automated guard for the M2-r2 layout
**Where:** `test/` (no Home test)
The ui-developer checked the fix with a throwaway test and then deleted it, following the no-new-tests instruction (Q6). A permanent `HomeView(days: const [])` test with text scale 2.0 in portrait and landscape that asserts "message bottom ≤ bar top" would catch this specific bug (it happened twice). Add it in TASK-006 when `HomeCubit` tests are written.

## Open items carried to merge (non-blocking)
- MINOR m3 (double push of `/clip`), m4 (DST in `formatDayHeader`), m5 (Lesson video area not shrinking): ticket them or fold them into TASK-006.
- NITs from rounds 1–2 (ClipRRect on every tile, shadow through glass, seek-button Semantics double label, file length, nested scroll in Lesson no-speech state, missing pure-function tests).
- Plan item 12 (manual device matrix, including blur performance in profile mode) is still TODO. Do it before release. It does not block code merge.

## Good things
- The fix is minimal and targeted: one extracted widget, no API change, and it follows the "widgets over helpers" rule.
- The doc comment records *why* the read must happen inside the body. It cites the `Scaffold` behavior and the review ID, which protects against the same mistake a third time.
- The history is now clean: tooling in `chore:`, the feature in `feat(ui):`, the review fix in `fix(ui):`. Each can be reverted on its own.

## Verdict: APPROVE WITH COMMENTS
All BLOCKER and MAJOR findings from rounds 1–2 (B1, M1, M2/M2-r2) are fixed, and m1, m2 and m6 are resolved. Format, analyze and the 102 tests pass. The remaining deferred MINORs (m3–m5) and the manual verification item 12 are tracked and do not block merge.
