# Handoff — TASK-005

## 1. architect — 2026-12-05 20:56
**Status:** DONE
**Plan items:** #1, #2, #3
**Files changed:**
- lib/core/theme/app_palette.dart (new): `AppPalette` (brand, video backdrops), `AppPaletteLight`, `AppPaletteDark`. Theme layer only; widgets must not import it.
- lib/core/theme/glass_tokens.dart (new): `GlassTokens` + `extension GlassThemeX on ThemeData { GlassTokens get glass }`
- lib/core/theme/app_theme.dart (rewritten): explicit `ColorScheme`s (no seed), `Radii`, component themes (transparent AppBar with no scrolled-under tint, pill Filled/Outlined/Text buttons ≥ 48 dp, Card = glass tint + border, progress colors), registers `GlassTokens`. Re-exports `GlassThemeX`. `Spacing` unchanged.
- lib/core/widgets/glass/glass_fill.dart, glass_surface.dart, glass_card.dart, glass_background.dart, glass_bottom_bar.dart (new)
- lib/core/widgets/state_icon_badge.dart (new): round tinted icon badge used by Empty/ErrorView
- lib/core/widgets/empty_view.dart, error_view.dart, loading_view.dart (restyled; keys unchanged)
- lib/app/app_routes.dart, lib/app/router.dart (routes changed)
- lib/features/clip_import/presentation/pages/clip_import_page.dart (added the `autoPick` field only; no behavior yet)
- lib/features/home/README.md, domain/entities/learned_words_day.dart, presentation/pages/home_page.dart (new)
- lib/core/README.md, lib/app/README.md (updated)
- test/app/app_test.dart, test/app/router_test.dart (reference fixes only, no new cases)
- docs/adr/0006-design-system-glass-and-palette.md (new)

**Contracts for the next agent:**
```dart
// Tokens. import 'package:cliplingo/core/theme/app_theme.dart' (re-exports GlassThemeX)
final glass = Theme.of(context).glass; // never null; falls back to GlassTokens.light/dark
glass.tint, glass.border, glass.highlight, glass.blurSigma, glass.radius, glass.shadow,
glass.brand /* decorative only */, glass.accent /* hanzi + vocab word */, glass.videoBackdrop,
glass.backgroundGradient
abstract final class Radii { small = 12; medium = 16; large = 20; pill = 999; }

// Glass widgets: lib/core/widgets/glass/<snake_name>.dart
const GlassBackground({required Widget child});   // also provides a BackdropGroup
const GlassSurface({required Widget child, EdgeInsetsGeometry? padding, BorderRadius? borderRadius});
const GlassCard({required Widget child, EdgeInsetsGeometry? padding, EdgeInsetsGeometry? margin,
    Color? color /* replaces tint, alpha included */, BorderRadius? borderRadius});
const GlassBottomBar({required Widget child});    // rounded top, SafeArea(top: false)
const GlassFill({required child, required BorderRadius borderRadius, padding, Color? color, bool opaque = false});
const StateIconBadge({required IconData icon, required Color background, required Color foreground});

// Routes
AppRoutes.home = '/'; AppRoutes.importClip = '/clip';
AppRoutes.clipLesson = '/clip/lesson'; AppRoutes.clipLessonSegment = 'lesson';
// '/'      -> const HomePage()
// '/clip'  -> const ClipImportPage(autoPick: true), sub-route 'lesson' -> LessonPage(clipPath from extra)
createAppRouter({String initialLocation = AppRoutes.home});

// Home
final class LearnedWord extends Equatable { word, pinyin, meaning }
final class LearnedWordsDay extends Equatable { DateTime day; List<LearnedWord> words }
class HomePage  // no Cubit; HomeView(days: const [], onChooseClip: () => context.push(AppRoutes.importClip))
class HomeView { const HomeView({required days, required onChooseClip}); static const chooseClipButtonKey = Key('home_choose_clip_button'); }

// Import
const ClipImportPage({this.autoPick = false, super.key}); final bool autoPick; // stored, not used yet
```
Final palette, light / dark: primary `#984536` / `#E8A595`, onPrimary `#FFFFFF` / `#5A1E14`, primaryContainer `#F3D3C9` / `#6E2E22`, surface `#F7EFE8` / `#2A201D`, onSurface `#3B2A26` / `#F2E6DF`, onSurfaceVariant `#6E5B55` / `#C9B5AD`, accent = primary, videoBackdrop `#1F1715` / `#000000`. **Two values were tuned from the spec** (light primary `#9E4A3A` → `#984536`, dark primaryContainer `#7A3426` → `#6E2E22`) so that the accent on the active line passes 4.5:1. The full ratio table is in ADR-0006. AC1's "terracotta `#9E4A3A`" now reads `#984536`.

**Checks:** `flutter pub get` ✅ · `flutter gen-l10n` ✅ (no ARB change) · `dart run build_runner build --delete-conflicting-outputs` ✅ · `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed. `flutter build apk --debug` was not run.

**Notes for ui-developer (items #4–#8):**
- **Page pattern:** `GlassBackground(child: Scaffold(backgroundColor: Colors.transparent, ...))`. The AppBar theme is already transparent with no scrolled-under tint. Wrap a blurred app bar yourself if you want one (`GlassSurface` counts toward the about-3 blur budget).
- **Blur budget:** use `GlassSurface` only for the app bar, bottom bar, video control bar and dialogs. Use `GlassCard` for everything repeated. Never put blur over the video texture. All glass widgets go opaque under `MediaQuery.highContrastOf`, so you do not need to handle it.
- **Active script line:** `GlassCard(color: scheme.primaryContainer, ...)` + 4 dp `scheme.primary` leading bar. Hanzi in `glass.accent` passes 4.62 (light) / 4.93 (dark) on it.
- **Item #4 (video overlays):** draw the double-tap indicator as white text/icons on `Colors.black` at ≥ 60% alpha (5.74:1 on a white frame; 54% is only 4.61:1). Use `glass.videoBackdrop` for the frame bars and `glass.radius` for the frame corners. `VideoProgressColors`: `playedColor: scheme.primary`, `bufferedColor: scheme.primary.withValues(alpha: .35)`, `backgroundColor: scheme.outlineVariant`. These are suggestions.
- **Item #7:** replace `lessonAccentColor(...)` (used in `lesson_line_tile.dart:27` and `lesson_vocab_section.dart:48`) with `Theme.of(context).glass.accent`, then delete `lesson_colors.dart`. That clears the AC1 grep for `0xFFD32F2F`/`0xFFEF9A9A`. No `0xFF3F51B5` remains in `lib/`.
- **Item #8:** `HomeView` in `home_page.dart` is a placeholder (plain Scaffold, AppBar `appTitle`, `FilledButton.icon` with `chooseClipButtonKey` in `bottomNavigationBar`, empty body). Replace its body and keep its constructor, `chooseClipButtonKey` and `HomePage`. With `GlassBottomBar` as `bottomNavigationBar` + `extendBody: true`, the Scaffold adds the bar height to the body's `MediaQuery.paddingOf(context).bottom`. Use that as the list's bottom padding (NFR4). ARB keys `homeEmptyMessage`, `homeToday` and `homeYesterday` are **not** added yet; I did not touch the ARB files.
- **Item #6:** `ClipImportPage.autoPick` exists and the router passes `true`. Implement the once-on-create `pickClip()` and the pop-on-first-cancel listener. Update the doc comment that says "implemented by item #6".

**Notes for item #9 (test reference fixes) and item #6:**
- Already fixed: `test/app/app_test.dart` now expects `HomePage` + `HomeView.chooseClipButtonKey` (the `EmptyView` assertion is replaced, not added to). In `test/app/router_test.dart`, the `"/"` case became `'"/clip" renders ClipImportPage'` with `initialLocation: AppRoutes.importClip`. The `/clip/lesson` cases are unchanged.
- **Risk once item #6 lands:** `router_test.dart` builds the real `ClipImportPage(autoPick: true)` with the real `ClipPickerSource` (file_picker). That happens in the `/clip` case and also under `LessonPage` in the three `/clip/lesson` cases, because GoRouter builds the parent route's page offstage. Auto-pick will then call the platform picker in tests. It probably surfaces as a `MissingPluginException` → failure, or a pending future. If those cases go red, the minimal reference fix is to register a mocked `ClipImportRepository` / `ClipPickerSource` in that test's `setUp` (override after `configureDependencies`) rather than adding cases. `clip_import_flow_test.dart` uses its own router with `ClipImportView`, so it is not affected.

**Blockers / questions:** none. One deviation for the orchestrator/reviewer to confirm: the two tuned palette hex values above (allowed by the spec's "architect may tune", recorded in ADR-0006).

## 3. ui-developer — 2026-12-05 21:40
**Status:** DONE
**Plan items:** #8
**Files changed:**
- lib/features/home/presentation/pages/home_page.dart (rewritten `HomeView`; `HomePage` and the `days`/`onChooseClip` constructor and `chooseClipButtonKey` are unchanged): `GlassBackground` + transparent `Scaffold` with `extendBody: true`; body is `HomeEmpty` when `days` is empty (FR6) or a `ListView.builder` of `HomeDaySection` with bottom padding = `MediaQuery.paddingOf(context).bottom + Spacing.s16` (NFR4); `bottomNavigationBar` is `HomeChooseClipBar`.
- lib/features/home/presentation/widgets/home_empty.dart (new): thin wrapper around the shared `EmptyView` (`Icons.menu_book_outlined` + message).
- lib/features/home/presentation/widgets/home_day_section.dart (new): `GlassCard` per day (header + `Divider` + `HomeWordTile`s) and the `formatDayHeader(context, day)` helper (Today / Yesterday / `DateFormat.yMMMMd(locale)` via `intl`).
- lib/features/home/presentation/widgets/home_word_tile.dart (new): `word (pinyin): meaning` rich text, word colored with `Theme.of(context).glass.accent`, same pattern as `LessonVocabSection._VocabLine`.
- lib/features/home/presentation/widgets/home_choose_clip_bar.dart (new): `GlassBottomBar` + full-width `FilledButton` with icon, reuses `clipImportChooseButton` ARB key; label is `Flexible` + `TextOverflow.ellipsis` so it cannot overflow at text scale 2.0.

**Widgets created/reused:**
- Created: `HomeEmpty`, `HomeDaySection` (+ `formatDayHeader`), `HomeWordTile`, `HomeChooseClipBar`.
- Reused: `EmptyView`, `GlassBackground`, `GlassCard`, `GlassBottomBar`, `Spacing`/`Radii` tokens, `Theme.of(context).glass`. No new shared `core/widgets/` were needed.

**Routes added:** none (the architect already wired `/` → `HomePage` in plan item #3).

**ARB keys added:** none — I did not edit `lib/l10n/arb/*.arb` (per my instructions). See **Notes** below for the keys still needed; `HomeChooseClipBar` already reuses the existing `clipImportChooseButton` and `appTitle` keys, so no new key was required there.

**Tests:** No new automated tests (per task instruction / Q6). Ran the existing suite only.
**Checks:** `dart format --set-exit-if-changed lib test` ✅ (added files already formatted) · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed (unchanged from the architect's run; item #8 touched no test file).

**Gaps vs. design:** none structurally — layout follows spec "Design → Layout notes" (transparent app bar titled `appTitle`, empty state above the pinned bar, `GlassBottomBar` with a full-width `FilledButton` "Choose a clip"). The two visible-string gaps below are the only deviation.

**Notes for the follow-up ARB pass (plan item #9/orchestrator):** the following strings are hardcoded in English in the widget files above (clearly commented in-file as a TODO note) because I was told not to edit ARB files. Please add these keys (copy from the plan's "New ARB keys" table) to `app_en.arb` and `app_vi.arb`, run `flutter gen-l10n`, and then swap the widgets to `context.l10n.<key>`:
- `homeEmptyMessage` — used in `home_empty.dart` ("Words from your lessons will appear here, grouped by day." / "Các từ bạn học từ mỗi clip sẽ hiện ở đây, theo từng ngày.")
- `homeToday` — used in `home_day_section.dart`'s `formatDayHeader` ("Today" / "Hôm nay")
- `homeYesterday` — used in the same helper ("Yesterday" / "Hôm qua")

**Blockers / questions:** none.

## 4. ui-developer — 2026-12-05 22:30
**Status:** DONE
**Plan items:** #7
**Files changed:**
- `lib/features/lesson/presentation/widgets/lesson_video_player.dart` (changed): `LessonVideoPlayer` renders the video inside `FixedAspectVideoFrame` (`videoSize: value.size`) wrapped in a `DoubleTapSeekLayer` (`onSeek: (delta) => seekBy(controller, delta)`). `_LessonPlaybackControls` is now a `GlassSurface` control bar with `[SeekButtons.back] [play/pause] [SeekButtons.forward] [VideoProgressIndicator]`; the scrub bar is themed with `VideoProgressColors(playedColor: primary, bufferedColor: primary@35%, backgroundColor: outlineVariant)`. `_VideoUnavailable` is now a `GlassCard` (dropped the raw `surfaceContainerHighest` `Container`).
- `lib/features/lesson/presentation/widgets/lesson_line_tile.dart` (changed): `Card` → `GlassCard` (+ an inner `ClipRRect` so the active-line leading bar doesn't square off the rounded corners); hanzi/leading-bar accent is `Theme.of(context).glass.accent` instead of the deleted `lessonAccentColor`.
- `lib/features/lesson/presentation/widgets/lesson_vocab_section.dart` (changed): `Card` → `GlassCard`; `_VocabLine.accent` is `theme.glass.accent`.
- `lib/features/lesson/presentation/widgets/lesson_failure_banner.dart` (changed): `Card` → `GlassCard` (tint overridden with `colorScheme.errorContainer`, same as before).
- `lib/features/lesson/presentation/widgets/lesson_loading_view.dart` (changed): spinner + message now sit in a `GlassCard`.
- `lib/features/lesson/presentation/widgets/lesson_script_view.dart` (changed): the `_TopSlot` "generating" strip (progress bar + message) is now a `GlassCard`; the lesson-failure banner path is unchanged (delegates to `LessonFailureBanner`, already a `GlassCard`).
- `lib/features/lesson/presentation/widgets/lesson_colors.dart` (deleted): `lessonAccentColor` / the red `0xFFD32F2F`/`0xFFEF9A9A` constants are gone; `grep "0xFFD32F2F\|0xFFEF9A9A" lib/` now returns nothing (AC1).
- `lib/features/lesson/presentation/pages/lesson_page.dart` (changed): `LessonView.build` wraps the `Scaffold` in `GlassBackground` (`backgroundColor: Colors.transparent`), per the architect's pattern. The existing `ConstrainedBox(maxHeight: 40% of viewport)` around `LessonVideoPlayer` is unchanged, so the 16:9 frame + control bar still shrink together and stay centered under the cap (FR11, AC17, R7). No other structural change: the phase-area `switch` and `_ScrollableFill` are untouched.

**Widgets created/reused:** reused `FixedAspectVideoFrame`, `DoubleTapSeekLayer`, `SeekButtons`, `seekBy`/`kSeekStep` (item #4, `lib/core/widgets/video/`), `GlassCard`, `GlassSurface`, `GlassBackground` (items #1/#2, `lib/core/widgets/glass/`), `Theme.of(context).glass` tokens. No new shared widgets were needed; nothing new added to `core/`.

**Routes added:** none (Lesson stays at `/clip/lesson`, unchanged by this item).

**Tests:** no new automated tests (task instruction / Q6; there is no `test/features/lesson/` directory to begin with). Ran only the existing suite.
**Checks:** `dart format lib` ✅ (0 changed) · `flutter analyze` ✅ no issues (fixed two `flutter_style_todos` info hints on my own in-code TODO comments by using `TODO(ui-developer): ...` style) · `flutter test` ✅ 102 passed, 0 failed · `grep -rn "0xFF3F51B5\|0xFFD32F2F\|0xFFEF9A9A" lib/` → clean (AC1).

**Gaps vs. design:** none structurally — the control-bar layout, 16:9 frame, double-tap zones and `GlassCard` restyle follow spec "Design → Layout notes" (`[⟲10] [▶] [10⟳] [—— scrub ——]`) and the architect's notes in handoff entry #1. One visible-string gap, same pattern as item #8's Home notes below.

**Notes for the follow-up ARB pass (plan item #9/orchestrator):** item #4's `videoSeekBack`/`videoSeekForward`/`videoSeekBackIndicator`/`videoSeekForwardIndicator` ARB keys are still not in `app_en.arb`/`app_vi.arb` (I did not edit ARB files per my instructions). I hardcoded English in `lesson_video_player.dart`, clearly marked `// TODO(ui-developer): TASK-005 ARB pass — ...`:
- `SeekButtons.back(label: 'Back 10 seconds', ...)` / `SeekButtons.forward(label: 'Forward 10 seconds', ...)` → should become `l10n.videoSeekBack` / `l10n.videoSeekForward`.
- `DoubleTapSeekLayer(backLabel: '-10s', forwardLabel: '+10s', ...)` → should become `l10n.videoSeekBackIndicator` / `l10n.videoSeekForwardIndicator`.
Once the keys from plan.md's "New ARB keys" table are added and `flutter gen-l10n` is run, swap these four call sites (both in `lesson_video_player.dart`) and the equivalent ones the Import-screen agent (items #5/#6) will have added in `clip_preview_player.dart`/`clip_playback_controls.dart`.

**Blockers / questions:** none.

## 2. ui-developer — 2026-12-05 21:40
**Status:** DONE
**Plan items:** #4
**Files changed:**
- `lib/core/widgets/video/video_seek.dart` (new): `kSeekStep` (10 s), pure `clampSeekTarget({position, delta, duration})`, `seekBy(VideoPlayerController, Duration)` (no-op if `!value.isInitialized`; seeks from the controller's latest position; `seekTo` alone keeps play/pause, FR14).
- `lib/core/widgets/video/fixed_aspect_video_frame.dart` (new): `FixedAspectVideoFrame({required videoSize, required child, frameAspectRatio = 16/9, maxHeight})` — `AspectRatio` → `ClipRRect(glass.radius)` → `ColoredBox(glass.videoBackdrop)` → `FittedBox(contain)` sized to `videoSize` → `child`; optional `maxHeight` via `ConstrainedBox`; centered. Falls back to showing `child` directly (no `FittedBox`) when `videoSize` is `Size.zero` (not yet initialized), so items 5/7 can still swap in a spinner/placeholder without this widget throwing on a zero size.
- `lib/core/widgets/video/seek_buttons.dart` (new): `abstract final class SeekButtons` with `seekBackButtonKey`/`seekForwardButtonKey` (`Key('video_seek_back')`/`Key('video_seek_forward')`, matches the plan's interface) plus two static widget builders, `SeekButtons.back({required label, onPressed})` / `SeekButtons.forward({...})`, so items 5/7 don't have to hand-roll the `IconButton` + `Semantics` + min-48dp wiring. `Icons.replay_10`/`forward_10`. Passing `onPressed: null` disables the button and sets `Semantics(enabled: false)` (AC23). No `AppLocalizations` import here — callers pass the already-localized `label` (NFR7, keeps `core/` l10n-agnostic).
- `lib/core/widgets/video/double_tap_seek_layer.dart` (new): `DoubleTapSeekLayer({required onSeek, required child, enabled = true, step = kSeekStep, backLabel, forwardLabel})`. Wraps `child` in a `Stack` with two `Expanded` `GestureDetector(behavior: opaque, onDoubleTap: enabled ? ... : null)` zones (left = `-step`, right = `+step`), each showing an `IgnorePointer`-ed, `AnimatedOpacity` dark-scrim (`Color(0x99000000)`, >=60% black) circular indicator with `Icons.fast_rewind`/`fast_forward` + text, fading in/out over 600 ms hold / 200 ms fade, both `Duration.zero` under `MediaQuery.disableAnimationsOf` (NFR5). `backLabel`/`forwardLabel` default to a plain `"-10s"`/`"+10s"` built from `step.inSeconds` when the caller doesn't pass a localized string.

**Contracts for the next agent:**
```dart
// lib/core/widgets/video/video_seek.dart
const Duration kSeekStep = Duration(seconds: 10);
Duration clampSeekTarget({required Duration position, required Duration delta, required Duration duration});
Future<void> seekBy(VideoPlayerController controller, Duration delta); // no-op if !isInitialized

// lib/core/widgets/video/fixed_aspect_video_frame.dart
class FixedAspectVideoFrame extends StatelessWidget {
  const FixedAspectVideoFrame({required Size videoSize, required Widget child,
      double frameAspectRatio = 16/9, double? maxHeight, super.key});
}
// Pass controller.value.size once initialized; Size.zero before that (shows `child` unfitted, e.g. a spinner).

// lib/core/widgets/video/seek_buttons.dart
abstract final class SeekButtons {
  static const seekBackButtonKey = Key('video_seek_back');
  static const seekForwardButtonKey = Key('video_seek_forward');
  static Widget back({required String label, VoidCallback? onPressed});
  static Widget forward({required String label, VoidCallback? onPressed});
}
// Usage: Row(children: [SeekButtons.back(label: l10n.videoSeekBack, onPressed: ready ? () => seekBy(controller, -kSeekStep) : null), playPause, SeekButtons.forward(...)])

// lib/core/widgets/video/double_tap_seek_layer.dart
class DoubleTapSeekLayer extends StatefulWidget {
  const DoubleTapSeekLayer({required ValueChanged<Duration> onSeek, required Widget child,
      bool enabled = true, Duration step = kSeekStep, String? backLabel, String? forwardLabel, super.key});
}
// Wrap only the FixedAspectVideoFrame, not the control bar (R6). onSeek: (delta) => seekBy(controller, delta).
```

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (97 files, 0 changed) · `flutter analyze` ✅ 0 issues in `lib/core/widgets/video/`; 2 pre-existing `flutter_style_todos` info hints in `lib/features/home/presentation/widgets/` (not from this item — see Notes) · `flutter test` ✅ 102 passed, 0 failed (no test files added or edited, per the no-new-tests instruction for this task).

**Notes for items #5/#6 (Import) and #7 (Lesson):**
- These 4 files are the only ones I touched. I did not touch `clip_preview_player.dart`, `clip_playback_controls.dart`, `lesson_video_player.dart`, any ARB file, `router.dart`, `di.dart` or `pubspec.yaml`, per the parallel-work file-ownership rule and this run's explicit instruction not to edit ARB files.
- **ARB keys needed but not added** (ARB edits are out of scope for me this run): `videoSeekBack` ("Back 10 seconds" / "Lùi 10 giây"), `videoSeekForward` ("Forward 10 seconds" / "Tới 10 giây"), `videoSeekBackIndicator` ("−10s" / "−10s"), `videoSeekForwardIndicator` ("+10s" / "+10s") — exact copy from plan.md "New ARB keys". Whoever adds them should pass `l10n.videoSeekBackIndicator`/`l10n.videoSeekForwardIndicator` as `DoubleTapSeekLayer.backLabel`/`forwardLabel` (currently falls back to a plain, non-localized `"-10s"`/`"+10s"`) and `l10n.videoSeekBack`/`l10n.videoSeekForward` as `SeekButtons.back/forward`'s `label`.
- `FixedAspectVideoFrame` expects `videoSize` = `controller.value.size` (zero before init — pass `Size.zero` or any size and gate rendering with your own spinner, same pattern as today's `ValueListenableBuilder` guards in `ClipPreviewPlayer`/`LessonVideoPlayer`).
- `DoubleTapSeekLayer.enabled` should be tied to the same "controller initialized" condition that gates the seek buttons, to satisfy AC23 on both.
- I noticed `lib/features/home/presentation/pages/home_page.dart` (modified) and `lib/features/home/presentation/widgets/` (new, with 2 `flutter_style_todos` info hints) already present in the working tree before I started — that's another agent's concurrent item #8 work, not mine; left untouched.

**Blockers / questions:** none.

## 6. test-engineer — 2026-12-05 23:40
**Status:** DONE
**Plan items:** #9
**Files changed:** none. Verified only; no reference fixes were needed because the architect (item #3, entry #1) and the item #5/#6/#7/#8 ui-developers had already made the required reference fixes incrementally (`test/app/app_test.dart` expects `HomePage` + `HomeView.chooseClipButtonKey`; `test/app/router_test.dart`'s `/clip` case uses `AppRoutes.importClip`/`ClipImportPage`). No new assertions, cases or test files were added, per Q6.
**Checks:**
- `git diff --stat main -- test/` → only `test/app/app_test.dart` (12 lines changed) and `test/app/router_test.dart` (4 lines changed); `git ls-files --others --exclude-standard -- test/` → empty (no new test files, confirms Q6).
- `dart format --set-exit-if-changed lib test` ✅ 96 files, 0 changed.
- `flutter analyze` ✅ no issues.
- `flutter test` ✅ **102 passed, 0 failed.** Full suite, including `test/app/router_test.dart` (`/clip` case builds the real `ClipImportPage(autoPick: true)`, as flagged as a risk in entry #1 — did not materialize, same result the item #5/#6 agent already reported in entry #4) and `test/features/clip_import/...`, `test/features/clip_import/presentation/widgets/clip_preview_player_test.dart`.
**Gaps found:** none — every existing test file already compiled and passed against the renamed routes/widgets from items #3, #5–#8. No bugs found; no reference fixes were needed on top of what prior agents already did.
**Blockers / questions:** none.

## 4. ui-developer — 2026-12-05 22:40
**Status:** DONE
**Plan items:** #5, #6
**Files changed:**
- `lib/features/clip_import/presentation/widgets/clip_preview_player.dart`: the video is now wrapped in `FixedAspectVideoFrame(videoSize: value.size, maxHeight: viewportHeight * 0.5)` (FR9, AC13-AC15) then `DoubleTapSeekLayer(onSeek: (delta) => seekBy(_controller, delta))` (FR13, AC21-AC23). The `showVideo`/`isInitialized` spinner guards (ADR-0002) and `pause()` are unchanged. Left `backLabel`/`forwardLabel` unset, so the layer's built-in non-localized `"-10s"`/`"+10s"` fallback is used for now (see Notes).
- `lib/features/clip_import/presentation/widgets/clip_playback_controls.dart`: row is now `[SeekButtons.back] [play/pause] [SeekButtons.forward] [position text]` (FR12, AC18-AC20, AC25), `playPauseButtonKey` unchanged. The whole control column (scrub bar + row) is wrapped in a `GlassSurface` (the "glass control row" from the design notes; this is the only new blur surface on this screen, well under the ~3 budget). `VideoProgressIndicator` now passes `VideoProgressColors(playedColor: scheme.primary, bufferedColor: scheme.primary.withValues(alpha: .35), backgroundColor: scheme.outlineVariant)`. Seek button labels are temporary hardcoded English strings (see Notes).
- `lib/features/clip_import/presentation/widgets/clip_info_card.dart`: wrapped in `GlassCard` (margin where the old `Padding` was, `padding: Spacing.s16`) instead of a plain `Padding` (FR16).
- `lib/features/clip_import/presentation/pages/clip_import_page.dart`: `ClipImportView` now takes `autoPick` (defaults false, forwarded from `ClipImportPage`) and wraps `Scaffold` in `GlassBackground` with `backgroundColor: Colors.transparent` (FR16). `initState` calls `cubit.pickClip()` once when `autoPick` is true and the state is still `initial` with no clip. A second `BlocListener` (added via `MultiBlocListener` alongside the existing confirm listener) fires exactly once, on the first transition away from `picking` after that auto-pick (`listenWhen` gated by an instance flag `_awaitingAutoPickResult` that is cleared the moment it fires), and pops only when that result is `initial` with `clip == null` (cancel, FR8/AC10/R5). A picker failure or a successful pick leaves the flag cleared without popping, so a later manual "Choose another"/retry never re-triggers the pop (R5). Behavior and keys (`useClipButtonKey`, `chooseAnotherButtonKey`, `playPauseButtonKey`, `EmptyView.actionButtonKey`, `ErrorView.retryButtonKey`) are unchanged.
- `lib/features/clip_import/presentation/widgets/clip_import_actions.dart`, `clip_import_empty.dart`: not changed — their `FilledButton`/`OutlinedButton`/`EmptyView` already pick up the palette and pill shape from the architect's global theme (item #1), so no widget-level edit was needed for FR16 there.

**Widgets created/reused:** Reused `FixedAspectVideoFrame`, `DoubleTapSeekLayer`, `SeekButtons`, `seekBy`/`kSeekStep` (item #4), `GlassSurface`, `GlassCard`, `GlassBackground` (items #1/#2). No new widgets created.

**Routes added:** none (architect already wired `/clip` → `ClipImportPage(autoPick: true)` in plan item #3).

**ARB keys added:** none — I did not edit `lib/l10n/arb/*.arb` per the file-ownership rule. See **Notes** below.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ 96 files, 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed, 0 failed (full suite, including `test/app/router_test.dart` and `test/app/app_test.dart`, which build the real `ClipImportPage(autoPick: true)` at `/clip` — the architect's predicted risk did not materialize: the repository's `ClipImportRepositoryImpl.pickClip()` already catches every error from the unmocked `file_picker` platform channel and resolves to `Err(UnknownFailure())` instead of throwing, so the auto-pick just ends in a harmless `failure` state in those tests and every existing assertion still passes). No test file was edited; no new test cases or files were added (Q6).

**Gaps vs. design:** none structurally — Import now matches the "Design → Layout notes" `[rounded 16:9 frame] → [glass control row] → [GlassCard info] → [actions]` layout.

**Notes for the follow-up ARB pass (plan item #9/orchestrator), same pattern as item #8's notes:**
- `videoSeekBack` ("Back 10 seconds" / "Lùi 10 giây") and `videoSeekForward` ("Forward 10 seconds" / "Tới 10 giây") are needed for `SeekButtons.back`/`.forward`'s `label` in `clip_playback_controls.dart` — currently hardcoded in English (the same two strings the item #4 agent already flagged as needed, now actually consumed here).
- `videoSeekBackIndicator` ("−10s") / `videoSeekForwardIndicator` ("+10s") are needed for `DoubleTapSeekLayer.backLabel`/`.forwardLabel` in `clip_preview_player.dart` — currently omitted, so the shared widget's own non-localized `"-10s"`/`"+10s"` fallback is shown instead.
- Once added and `flutter gen-l10n` is run, swap both call sites to `context.l10n.videoSeekBack` / `.videoSeekForward` / `.videoSeekBackIndicator` / `.videoSeekForwardIndicator`.
- Lesson screen (item #7, parallel agent) will need the same four keys for its own seek buttons/indicator — one ARB edit should cover both screens.

**Blockers / questions:** none.

## 5. ui-developer — 2026-12-05 23:10
**Status:** DONE
**Plan items:** ARB follow-up for #4–#8 (no plan number; new row added in plan.md)
**Files changed:**
- `lib/l10n/arb/app_en.arb`, `lib/l10n/arb/app_vi.arb` (changed): added `videoSeekBack`, `videoSeekForward`, `videoSeekBackIndicator`, `videoSeekForwardIndicator`, `homeEmptyMessage`, `homeToday`, `homeYesterday` — exact copy from plan.md's "New ARB keys" table. Ran `flutter gen-l10n` (via `l10n.yaml`) to regenerate `AppLocalizations`.
- `lib/features/clip_import/presentation/widgets/clip_playback_controls.dart`: `SeekButtons.back/forward` now pass `l10n.videoSeekBack`/`l10n.videoSeekForward` (was hardcoded English); removed the `TODO(TASK-005-arb)` comment.
- `lib/features/clip_import/presentation/widgets/clip_preview_player.dart`: added `context.l10n` import; `DoubleTapSeekLayer` now passes `backLabel: l10n.videoSeekBackIndicator` / `forwardLabel: l10n.videoSeekForwardIndicator` (previously omitted, so the shared widget's non-localized `-10s`/`+10s` fallback was shown).
- `lib/features/lesson/presentation/widgets/lesson_video_player.dart`: `DoubleTapSeekLayer.backLabel`/`.forwardLabel` and `SeekButtons.back/forward`'s `label` now use `context.l10n.videoSeekBackIndicator`/`.videoSeekForwardIndicator`/`.videoSeekBack`/`.videoSeekForward` (was hardcoded English / a plain `"-${kSeekStep.inSeconds}s"` string); removed the three `TODO(ui-developer)` comments.
- `lib/features/home/presentation/widgets/home_empty.dart`: `EmptyView.message` now `context.l10n.homeEmptyMessage`; removed the follow-up doc comment.
- `lib/features/home/presentation/widgets/home_day_section.dart`: `formatDayHeader` now returns `context.l10n.homeToday`/`.homeYesterday` instead of literal `'Today'`/`'Yesterday'`; removed the follow-up doc comment.

**Widgets created/reused:** none created; only wired existing `SeekButtons`, `DoubleTapSeekLayer`, `EmptyView` to localized strings.

**Routes added:** none.

**ARB keys added:** `videoSeekBack`, `videoSeekForward`, `videoSeekBackIndicator`, `videoSeekForwardIndicator`, `homeEmptyMessage`, `homeToday`, `homeYesterday` (en + vi, both ARB files).

**Tests:** no new automated tests (per task instruction). Ran the existing 102-test suite only.
**Checks:** `flutter gen-l10n` ✅ · `dart format --set-exit-if-changed lib test` ✅ 96 files, 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed, 0 failed.

**Gaps vs. design:** none — this pass only replaced hardcoded strings with `context.l10n.<key>`; no layout or behavior change.

**Blockers / questions:** none.

## 7. code-reviewer — 2026-12-05 23:55
**Status:** DONE (verdict: REQUEST CHANGES, round 1)
**Plan items:** review (no plan row)
**Files changed:**
- docs/tasks/TASK-005/review.md (new, Round: 1)
**Checks:** `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed · AC1 grep ✅ · ADR-0006 contrast table recomputed ✅ (matches code)
**BLOCKER / MAJOR (owner):**
- 🔴 B1: `DoubleTapSeekLayer` is passed as `FixedAspectVideoFrame.child`, so it sits inside the `FittedBox` scaled to pixel `videoSize`. The indicator renders at ~0.1–0.2 scale (unreadable), and for portrait clips the tap halves cover only the pillarboxed picture, not the frame (AC21, FR13). Owner: **ui-developer** (add an `overlay` slot to `FixedAspectVideoFrame`, outside the `FittedBox`; update both players).
- 🟠 M1: under `disableAnimations` the indicator hide timer is `Duration.zero`, so it is never painted (FR13/NFR5). Owner: **ui-developer**.
- 🟠 M2: Home empty state is centered over the area behind the `extendBody` bar. In landscape at text scale 2.0 it is partly hidden and can overflow (AC7/NFR4). Owner: **ui-developer**.
**MINOR (fix or ticket):** m1 dark failure-banner "Try again" 4.45:1 (ui-developer + architect ADR row) · m2 stale-position compounding in `seekBy` (ui-developer) · m3 double push of `/clip` from Home (ui-developer) · m4 DST in `formatDayHeader` (ui-developer) · m5 the Lesson video area does not shrink with the 16:9 frame (ui-developer) · m6 unrelated `.claude/` tooling bundled in TASK-005 commits (orchestrator/pr-creator)
**Notes for ui-developer:** fixes are concrete in review.md. No new tests required (Q6); re-run format/analyze/test after.
**Blockers / questions:** none

## 8. ui-developer — 2026-12-05 (review round 1 fixes)
**Status:** DONE
**Plan items:** review round 1 fixes row (B1, M1, M2, m1, m2)
**Files changed:**
- `lib/core/widgets/video/fixed_aspect_video_frame.dart`: added an `overlay` slot. The frame's `ColoredBox` now wraps a `Stack(fit: StackFit.expand)` with the fitted `child` (or raw `child` when `videoSize` is zero) underneath, and `?overlay` on top — drawn at the frame's real, unscaled size, outside the `FittedBox` (B1).
- `lib/features/clip_import/presentation/widgets/clip_preview_player.dart`: `DoubleTapSeekLayer` moved from `FixedAspectVideoFrame.child` to its `overlay`; `child` is now plain `VideoPlayer(_controller)`; the layer's own `child` is `const SizedBox.expand()` (B1).
- `lib/features/lesson/presentation/widgets/lesson_video_player.dart`: same move for `FixedAspectVideoFrame.overlay`/`child` (B1).
- `lib/core/widgets/video/double_tap_seek_layer.dart`: doc comment updated to say "pass as `overlay`, not `child`"; `_handleDoubleTap`'s hide timer is now always `Duration(milliseconds: 600)` regardless of `disableAnimations` — only `_SeekIndicator`'s `AnimatedOpacity` duration (200ms → 0) still reacts to it (M1).
- `lib/core/widgets/empty_view.dart`: `build` now wraps the content in `LayoutBuilder` → `SingleChildScrollView` → `ConstrainedBox(minHeight: available space)` → `Center` instead of a plain `Center`, so it scrolls instead of overflowing when it does not fit (M2). This is shared by `HomeEmpty`, `ClipImportEmpty` and the Lesson no-speech `EmptyView`, all for free.
- `lib/features/home/presentation/pages/home_page.dart`: the empty-state branch is now wrapped in `Padding(bottom: MediaQuery.paddingOf(context).bottom)` (which reflects the pinned `HomeChooseClipBar`'s height, via `extendBody` + `SafeArea(bottom: false)`), matching `_HomeDayList`'s existing bottom padding (M2).
- `lib/features/lesson/presentation/widgets/lesson_failure_banner.dart`: the "Try again" `TextButton` now sets `style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onErrorContainer)` instead of the theme-default `primary`, which was 4.45:1 on dark `errorContainer` (m1).
- `docs/adr/0006-design-system-glass-and-palette.md`: added `primary`/`onErrorContainer` on `errorContainer` rows to both the light and dark contrast tables (12.77 light, 4.45-fail / 7.17-pass dark), and corrected the dark `onSurface`-on-glass ratio from 13.04 to the actual 13.58 (nit).
- `lib/core/widgets/video/video_seek.dart`: added a private `Expando<Duration> _pendingSeekTarget` keyed by controller; `seekBy` now bases its target on the pending in-flight target (if any) instead of `controller.value.position`, so two rapid double-taps compound to ±20s instead of reading the same stale position twice (m2).

**Not done (left for later per task instruction):** m3 (double push of `/clip` from Home), m4 (DST in `formatDayHeader`), m5 (Lesson video area not shrinking with the 16:9 frame). m6 (unrelated `.claude/` tooling bundled in TASK-005 commits) is explicitly **not mine to fix** — flagging it to the orchestrator/pr-creator as the review already recommended (move to a separate `chore:` commit/PR before merging).

**Checks:** `dart format --set-exit-if-changed lib test` ✅ 96 files, 0 changed · `flutter analyze` ✅ no issues (also cleared two new `prefer_if_elements_to_conditional_expressions`/`use_null_aware_elements`/`sort_child_properties_last` info hints introduced by my own edits) · `flutter test` ✅ **102 passed, 0 failed**, full existing suite, no new test files or cases (Q6).

**Blockers / questions:** none. Flag for the orchestrator: m6 (`.claude/**` tooling bundled into TASK-005 commits) is still unaddressed and is not ui-developer-owned.

## 9. code-reviewer — 2026-12-05 (review round 2)
**Status:** DONE (verdict: REQUEST CHANGES, round 2)
**Plan items:** review (no plan row)
**Files changed:**
- docs/tasks/TASK-005/review.md (round 2 appended, `Round: 2`)
**Checks:** `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed · AC1 grep ✅
**Round-1 fixes:** B1 ✅ · M1 ✅ · m1 ✅ · m2 ✅ · M2 ❌ (see below) · m6 ⚠️ partial (`.claude/**` split out ✅; `.gitignore`/`README_CLAUDE_CODE.md`/`scripts/ai-pipeline.sh` kit hunks still in the TASK-005 commit)
**BLOCKER / MAJOR (owner):**
- 🟠 M2-r2: `home_page.dart` L62-L64 reads `MediaQuery.paddingOf(context)` with `HomeView.build`'s context, which is above the `Scaffold`, so it gets the system inset rather than the `extendBody` bar height (that `MediaQuery` exists only inside the body). The empty state is still partly hidden under the pinned bar in landscape at text scale 2.0 (AC7/NFR4). Owner: **ui-developer**. Fix: extract `_HomeEmptyBody` (or use a `Builder`) so the `Padding` reads `MediaQuery` from inside the body.
**MINOR:** m6-r2: move the kit hunks in `.gitignore`, `README_CLAUDE_CODE.md` and `scripts/ai-pipeline.sh` to the `chore:` commit, and retitle the TASK-005 commit or PR as `feat(ui): …` (owner: **pr-creator / orchestrator**). m3/m4/m5 are still deferred.
**Blockers / questions:** none

## 10. ui-developer — 2026-12-05 (review round 2 fix: M2-r2)
**Status:** DONE
**Plan items:** review round 2 fix row (no original plan #; added as an extra row near items 5-8)
**Files changed:**
- `lib/features/home/presentation/pages/home_page.dart`: round-1's `Padding(bottom: MediaQuery.paddingOf(context).bottom)` read `MediaQuery` from `HomeView.build`'s own context, which sits **above** the `Scaffold`. `extendBody: true` only inserts the bar-height-aware `MediaQuery` update inside the `Scaffold`'s body subtree, so that read only ever saw the raw system inset (about 34 dp portrait, often 0 landscape), never the pinned `HomeChooseClipBar`'s real height. Extracted a new private widget `_HomeEmptyBody` (a `StatelessWidget`, not a `Builder`, to keep the file's widget-over-helper style) and placed it as the empty-state branch inside `SafeArea`/`Scaffold.body`. Its own `build` context is a descendant of the body's `MediaQuery`, so `MediaQuery.paddingOf(context).bottom` there now equals the bar height. Updated `HomeView`'s doc comment, which wrongly said "matching `_HomeDayList`" (the review's exact wording for the mistake).
**Contracts for the next agent:** no public API change. `HomeView` keys and constructor are unchanged (`chooseClipButtonKey`, `days`, `onChooseClip`).
**Verification (not committed):** wrote a throwaway widget test pumping `HomeView(days: const [])` inside `MaterialApp` with `TextScaler.linear(2.0)`, at `Size(390, 844)` (portrait) and `Size(844, 412)` (landscape), and printed every `Text` widget's `Rect` plus the `HomeChooseClipBar`'s `Rect.top`. Before the fix (reusing round-1's flawed read) the empty message's bottom was below the bar's top in both orientations. After this fix: portrait message bottom `662.0` < bar top `772.0`; landscape message bottom `336.0` < bar top `340.0`. Deleted the test file afterward, per the task instruction not to add new test files/cases (Q6, and this task explicitly said no new tests).
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 96 files, 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed, 0 failed (full existing suite, unchanged)
**Notes for next agent:** m6-r2 (kit files in `.gitignore`/`README_CLAUDE_CODE.md`/`scripts/ai-pipeline.sh` still mixed into the TASK-005 commit, and commit retitling) remains the **pr-creator/orchestrator**'s job, not touched here. m3/m4/m5 remain deferred to TASK-006 as before.
**Blockers / questions:** none

## 11. code-reviewer — 2026-12-05 (review round 3, final)
**Status:** DONE (verdict: APPROVE WITH COMMENTS)
**Plan items:** review (no plan row)
**Files changed:**
- docs/tasks/TASK-005/review.md (round 3 appended, `Round: 3`)
**Checks:** `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed · AC1 grep ✅
**Round-2 fixes:** M2-r2 ✅ (`_HomeEmptyBody` reads `MediaQuery` inside the `Scaffold` body; AC7/NFR4 now pass) · m6-r2 ✅ (`.claude/**`, `.gitignore`, `README_CLAUDE_CODE.md`, `scripts/ai-pipeline.sh` appear only in `06db506 chore:`; feature commit retitled `feat(ui):`)
**BLOCKER / MAJOR (owner):** none
**Notes for pr-creator:** m3/m4/m5 are deferred MINORs for TASK-006. Plan item 12 (manual device matrix, test-engineer) is still TODO. Mention both in the PR description. Optional NIT: add a Home empty-state text-scale-2.0 layout test in TASK-006.
**Blockers / questions:** none

## 12. architect — 2026-12-05 (environment fix: Gradle JDK for build check)
**Status:** DONE
**Plan items:** none (environment fix for Stage 6 build step; no TASK-005 code touched)
**Files changed:**
- android/gradle.properties: added `org.gradle.java.home=/Users/inmac/Library/Java/JavaVirtualMachines/jbr-17.0.11/Contents/Home` with a comment that the path is machine-specific. Gradle 8.14 supports Java 17-21, and this machine's default JDK is Java 25 (the env gap first noted in TASK-001). The pin is project-local; no `flutter config --jdk-dir` or global changes.
- docs/adr/0001-flutter-architecture.md: one Consequences bullet that records the pin and says to adjust or remove it on other machines.
**Checks:** `flutter build apk --debug --dart-define-from-file=config/dev.json` ✅ built `build/app/outputs/flutter-apk/app-debug.apk` (46.8s). The remaining "restricted method System::load" warnings come from the Gradle client launcher running on Java 25. They are harmless because the daemon builds on the pinned JDK 17.
**Notes for pr-creator:** the environment fix can go in its own `chore(android): pin Gradle JDK to 17` commit, separate from the `feat(ui)` commit.
**Blockers / questions:** none
