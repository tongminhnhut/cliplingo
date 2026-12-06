# Plan — TASK-005

> Revision 2 (2026-12-05): the user resolved Q1–Q7 and Q9 (see spec). Changes from revision 1:
> - Persistence items P1–P4 moved to **TASK-006**.
> - The 16:9 frame now also applies to the Lesson screen (item 7).
> - Auto-pick from Home is confirmed (item 6).
> - **The new automated-test items (old #10, #11) are dropped (Q6).** Item 9 only fixes existing tests so they still compile. Item 12 is **manual verification, not an automated-test task**.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Palette and theme tokens.** Add `lib/core/theme/app_palette.dart` with light and dark constants from the spec "Palette" table. Add `glass_tokens.dart`: `ThemeExtension<GlassTokens>` with tint, border, highlight gradient, blurSigma, radius, shadow, `brand`, `accent`, `videoBackdrop`, backgroundGradient, plus `copyWith`/`lerp`. Rewrite `AppTheme._build` to use an explicit `ColorScheme` (no seed) and component themes: transparent AppBar with no scrolled-under tint, large-radius Filled/Outlined/Text buttons, Card, progress indicators. Keep `Spacing` and add `Radii` if needed. Write ADR `docs/adr/0006-design-system-glass-and-palette.md`, covering the palette with the final contrast ratios (AC3), the decorative-only rule for `brand`, the blur budget (NFR2), the high-contrast fallback (NFR3), shared video widgets in `core/`, and persistence deferred to TASK-006 | architect | – | no | AC1–AC3 | DONE |
| 2 | ARCH | **Shared glass widgets** in `lib/core/widgets/glass/`:<br>• `GlassBackground`: gradient plus a soft brand glow.<br>• `GlassSurface`: ClipRRect + `BackdropFilter`/`.grouped` + tint + border + highlight. Opaque when `MediaQuery.highContrastOf` is on.<br>• `GlassCard`: same look, **no blur**.<br>• `GlassBottomBar`: safe-area aware `GlassSurface` for pinned actions.<br>Restyle `EmptyView`, `ErrorView` and `LoadingView` without changing their keys. Keep each file under ~150 lines | architect | 1 | no | AC4, AC5 | DONE |
| 3 | ARCH | **Routes and home skeleton.**<br>• `AppRoutes`: `home='/'`, `importClip='/clip'`, `clipLesson='/clip/lesson'`, `clipLessonSegment='lesson'`. Update the doc comments.<br>• `router.dart`: `/` → `HomePage`; `/clip` → `ClipImportPage(autoPick: true)` with a `lesson` sub-route (same `extra` mapping); default `initialLocation` = `AppRoutes.home`.<br>• Create `lib/features/home/`: domain entities `LearnedWordsDay` and `LearnedWord`, plus a placeholder `HomePage`.<br>• Reference fixes only in `test/app/router_test.dart` and `test/app/app_test.dart`, so the suite stays green. No new cases | architect | – | yes (with 1, 2) | AC6, AC12, AC26 | DONE |
| 4 | UI | **Shared video components** in `lib/core/widgets/video/`:<br>• `video_seek.dart`: `kSeekStep`, pure `clampSeekTarget`, and `seekBy(VideoPlayerController, Duration)`, which uses the latest `controller.value.position` and does nothing if the controller is not initialized.<br>• `FixedAspectVideoFrame`: 16:9 `AspectRatio` → `ColoredBox(videoBackdrop)` → `FittedBox(BoxFit.contain)` → `SizedBox(video size)` → child; rounded clip; optional `maxHeight`.<br>• `SeekButtons`: `seekBackButtonKey`/`seekForwardButtonKey`, `Icons.replay_10`/`forward_10`, tooltip and semantics, at least 48 dp.<br>• `DoubleTapSeekLayer`: two halves with `onDoubleTap` and `HitTestBehavior.opaque`, a fading "−10s"/"+10s" indicator on a dark scrim, honours `disableAnimations`, no-op when `enabled` is false.<br>Adds the seek ARB keys (en + vi) | ui-developer | 1, 2 | no | AC13, AC14, AC18–AC23, AC25 | DONE |
| 5 | UI | **Import screen: 16:9 frame and seek.**<br>• `ClipPreviewPlayer`: render `VideoPlayer` inside `FixedAspectVideoFrame` (maxHeight ≈ 50% of the viewport), wrapped in `DoubleTapSeekLayer`. Keep the `showVideo`/initialized spinner guards (ADR-0002) and `pause()`.<br>• `ClipPlaybackControls`: `[back] [play/pause] [forward]` plus position text, themed `VideoProgressColors`. Keep `playPauseButtonKey`.<br>• Reference fixes only in `clip_preview_player_test.dart` if its finders break | ui-developer | 4 | yes (with 7, 8) | AC13–AC16, AC18–AC23, AC25 | DONE |
| 6 | UI | **Import screen: auto-pick from Home and restyle.**<br>• `ClipImportPage({bool autoPick = false})`: when `autoPick` is true, call `pickClip()` once on create.<br>• `BlocListener` pops with `context.pop()` only when `autoPick` is true **and** that first pick ends `picking → initial` with `clip == null` (cancel from Home, AC10).<br>• A picker failure stays on Import with `ErrorView` (AC11).<br>• Glass scaffold and app bar; `ClipInfoCard` becomes a `GlassCard`; restyle `ClipImportActions`; keep `ClipImportEmpty` as the fallback.<br>• No Cubit change. Reference fixes only in `clip_import_view_test.dart` / `clip_import_flow_test.dart` if needed | ui-developer | 2, 3, 5 | no (same files as 5) | AC9–AC11, AC16, AC26 | DONE |
| 7 | UI | **Lesson screen: 16:9 frame, seek and restyle.**<br>• `LessonVideoPlayer`: video inside `FixedAspectVideoFrame` (FR11). The whole video area, frame plus controls, stays within the existing 40% cap in `LessonView`. Wrap the video in `DoubleTapSeekLayer`.<br>• `_LessonPlaybackControls`: row `[back][play][forward][scrub]` in a glass control bar. Restyle `_VideoUnavailable`, which still replaces the frame.<br>• `LessonLineTile`, `LessonVocabSection`, `LessonFailureBanner`, `LessonLoadingView` and `_TopSlot` switch to `GlassCard` and the palette. No `BackdropFilter` inside the script (NFR2).<br>• Replace `lessonAccentColor` with `GlassTokens.accent`.<br>• `LessonPage` gets `GlassBackground`.<br>• No Cubit change | ui-developer | 4 | yes (with 5, 8) | AC4, AC17–AC25, AC26 | DONE |
| 8 | UI | **Home screen (presentation only, FR7).**<br>• `HomePage` has no Cubit and passes `days: const []`, so the empty state always shows and there is no fake data.<br>• `HomeView({required List<LearnedWordsDay> days, required VoidCallback onChooseClip})`.<br>• Widgets: `HomeEmpty`; `HomeDaySection` with a header from a `formatDayHeader` helper (Today / Yesterday / `DateFormat.yMMMMd(locale)`); `HomeWordTile` (`word (pinyin): meaning`, word in the accent color); `HomeChooseClipBar` (`GlassBottomBar` + `FilledButton`, key `HomeView.chooseClipButtonKey`).<br>• Give the list bottom padding equal to the bar height.<br>• `onChooseClip` calls `context.push(AppRoutes.importClip)`.<br>• ARB keys | ui-developer | 2, 3 | yes (with 5, 7) | AC6–AC10, AC12 | DONE |
| 9 | TEST | **Existing-test reference fixes only (no new cases or files).** Run `flutter test`. Fix only the references that broke because of items 3, 5, 6, 7 and 8: route paths, `HomePage` as the start screen, auto-pick default, moved or renamed widgets. Do not add assertions, cases or new test files (Q6). Items 3, 5 and 6 may already have done some of these fixes; this item confirms the whole suite compiles and passes | test-engineer | 3, 5–8 | no | AC26 | DONE |
| — | UI | **ARB follow-up for items #4–#8.** Added `videoSeekBack`, `videoSeekForward`, `videoSeekBackIndicator`, `videoSeekForwardIndicator`, `homeEmptyMessage`, `homeToday`, `homeYesterday` (en + vi) to `lib/l10n/arb/app_en.arb`/`app_vi.arb`, ran `flutter gen-l10n`, and wired every hardcoded string left by items #4–#8 to `context.l10n.<key>` in `clip_playback_controls.dart`, `clip_preview_player.dart`, `lesson_video_player.dart`, `home_empty.dart` and `home_day_section.dart`. See handoff.md entry below | ui-developer | 4–8 | no | AC1–AC26 (strings only) | DONE |
| — | UI | **Review round 1 fixes (B1, M1, M2, m1, m2).** Added an `overlay` slot to `FixedAspectVideoFrame`, drawn outside the `FittedBox` at the frame's real size; moved `DoubleTapSeekLayer` into that slot in `clip_preview_player.dart` and `lesson_video_player.dart` (B1). Always hold the double-tap indicator visible for 600 ms, only skip the fade under `disableAnimations` (M1). Made `EmptyView` scroll-safe (`LayoutBuilder`/`SingleChildScrollView`/`ConstrainedBox(minHeight)`) and padded Home's empty state by the pinned bar height (M2). `LessonFailureBanner`'s "Try again" now uses `onErrorContainer` (7.17/12.77, documented in ADR-0006) instead of the default `primary` (4.45 dark, m1). `seekBy` now tracks the last requested target per controller via an `Expando`, so rapid repeated seeks compound instead of reading a stale `value.position` (m2). m3–m6 left for later (m6 flagged to the orchestrator, not touched). See handoff.md entry below | ui-developer | 4–8 | no | AC7, AC21, NFR1, NFR4, NFR5 | DONE |
| — | UI | **Review round 2 fix (M2-r2).** Round-1's M2 fix read `MediaQuery.paddingOf(context)` from `HomeView.build`'s own context, which sits above the `Scaffold`, so it only ever saw the system inset and not `extendBody`'s bottom-bar height; the empty state still sat partly under the pinned bar in landscape at text scale 2.0 (AC7, NFR4). Extracted `_HomeEmptyBody`, a separate widget placed inside the `Scaffold`'s body, so its own `build` context is a descendant of the `MediaQuery` that `extendBody` inserts there; its `MediaQuery.paddingOf(context).bottom` now equals the bar height. Verified with a throwaway widget test (not committed) at text scale 2.0: portrait message bottom 662 < bar top 772; landscape message bottom 336 < bar top 340. See handoff.md entry below | ui-developer | 4–8 | no | AC7, NFR4 | DONE |
| 12 | TEST | **Manual verification (not an automated-test task).** Run on an iOS simulator and an Android device, in light and dark mode:<br>• 9:16, 16:9 and 2.39:1 clips in the 16:9 frame on Import **and** Lesson.<br>• ±10 s via buttons and double-tap on both screens, including the clamps at 0 and at the end, and line re-highlight on Lesson.<br>• Home: empty state, pinned button, choose → cancel → Home, choose → pick → Use → Lesson → back → back.<br>• Text scale 2.0 in portrait and landscape.<br>• TalkBack/VoiceOver labels for the seek buttons.<br>• High contrast on → opaque glass.<br>• **Blur performance**: DevTools frame chart in profile mode while scrolling a ~3-min lesson during playback, and while scrolling Home.<br>• Contrast spot-check against the ADR-0006 table.<br>Save screenshots to `docs/tasks/TASK-005/screenshots/` and record the results in `handoff.md` | test-engineer | 5–9 | no | AC1, AC2, AC4–AC25 | TODO |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

Items #10 and #11 (new unit and widget tests) are **dropped** (Q6). Their numbers are intentionally unused so item 12 keeps its number.

**Order:** 1 → 2 (3 can run in parallel with 1 and 2) → 4 → {5 → 6}, 7 and 8 in parallel → 9 → 12.

**Shared-file rule for the parallel UI items (5/6, 7, 8):** only one agent at a time edits `lib/l10n/arb/*.arb`, `lib/app/router.dart`, `lib/app/di.dart` and `pubspec.yaml`. Item 4 adds all seek ARB keys. Items 7 and 8 list any extra keys under **Notes** in `handoff.md`, and the orchestrator applies them in one pass. No DI change is expected, since Home has no Cubit. No `pubspec.yaml` change is expected (NFR8).

### Moved to TASK-006 (Q1 resolved) — for reference only, not part of this task
| Tag | Item |
|---|---|
| ARCH | ADR for a local DB (suggested `drift`), `core/database/`, DI registration, bootstrap init, schema v1 for learned words |
| API | `LearnedWordsRepository` (`Stream<List<LearnedWordsDay>> watchByDay()`, `recordLessonVocabulary(...)`): DAO, impl, mapper |
| LOGIC | `HomeCubit` plus the hook that records vocabulary when `LessonCubit` reaches `ready` (through an injected repository, never Cubit-to-Cubit) |
| UI | `HomePage` provides `HomeCubit` and maps its states onto the `HomeView` from item 8 |

## Interfaces agreed between layers
```dart
// lib/core/theme/glass_tokens.dart
@immutable
final class GlassTokens extends ThemeExtension<GlassTokens> {
  const GlassTokens({
    required this.tint,            // surface color incl. alpha
    required this.border,          // 1 dp border color incl. alpha
    required this.highlight,       // top highlight gradient
    required this.blurSigma,       // ~20-24
    required this.radius,          // e.g. 20
    required this.shadow,          // List<BoxShadow>
    required this.brand,           // #C4695A, decorative only (NFR1)
    required this.accent,          // hanzi / vocab word (#9E4A3A | #E8A595)
    required this.videoBackdrop,   // letterbox/pillarbox fill
    required this.backgroundGradient,
  });
  static const light = ...; static const dark = ...;
}
// Access: Theme.of(context).extension<GlassTokens>() (null-safe helper extension allowed)

// lib/core/widgets/glass/
class GlassBackground extends StatelessWidget { const GlassBackground({required this.child, super.key}); }
class GlassSurface extends StatelessWidget {   // blurred; at most ~3 per screen
  const GlassSurface({required this.child, this.padding, this.borderRadius, super.key});
}
class GlassCard extends StatelessWidget {      // no blur; for lists
  const GlassCard({required this.child, this.padding, this.margin, this.color, this.borderRadius, super.key});
}
class GlassBottomBar extends StatelessWidget { const GlassBottomBar({required this.child, super.key}); }

// lib/core/widgets/video/video_seek.dart
const Duration kSeekStep = Duration(seconds: 10);
Duration clampSeekTarget({required Duration position, required Duration delta, required Duration duration});
Future<void> seekBy(VideoPlayerController controller, Duration delta); // no-op if !isInitialized

// lib/core/widgets/video/
class FixedAspectVideoFrame extends StatelessWidget {
  const FixedAspectVideoFrame({required this.videoSize, required this.child,
      this.frameAspectRatio = 16 / 9, this.maxHeight, super.key});
}
class SeekButtons {
  static const seekBackButtonKey = Key('video_seek_back');
  static const seekForwardButtonKey = Key('video_seek_forward');
}
class DoubleTapSeekLayer extends StatefulWidget {
  const DoubleTapSeekLayer({required this.onSeek /* ValueChanged<Duration> delta */, required this.child,
      this.enabled = true, super.key});
}

// lib/features/home/domain/entities/learned_words_day.dart
final class LearnedWord extends Equatable { const LearnedWord({required this.word, required this.pinyin, required this.meaning}); }
final class LearnedWordsDay extends Equatable { const LearnedWordsDay({required this.day, required this.words}); final DateTime day; final List<LearnedWord> words; }

// lib/features/home/presentation/pages/home_page.dart
class HomeView extends StatelessWidget {
  const HomeView({required this.days, required this.onChooseClip, super.key});
  static const chooseClipButtonKey = Key('home_choose_clip_button');
}

// lib/features/clip_import/presentation/pages/clip_import_page.dart
const ClipImportPage({this.autoPick = false, super.key});

// lib/app/app_routes.dart
static const home = '/'; static const importClip = '/clip';
static const clipLesson = '/clip/lesson'; static const clipLessonSegment = 'lesson';
```

**New ARB keys (en / vi):**

| Key | en | vi |
|---|---|---|
| `videoSeekBack` | "Back 10 seconds" | "Lùi 10 giây" |
| `videoSeekForward` | "Forward 10 seconds" | "Tới 10 giây" |
| `videoSeekBackIndicator` | "−10s" | "−10s" |
| `videoSeekForwardIndicator` | "+10s" | "+10s" |
| `homeEmptyMessage` | "Words from your lessons will appear here, grouped by day." | "Các từ bạn học từ mỗi clip sẽ hiện ở đây, theo từng ngày." |
| `homeToday` | "Today" | "Hôm nay" |
| `homeYesterday` | "Yesterday" | "Hôm qua" |

Reuse `appTitle` and `clipImportChooseButton`. The ui-developer finalizes the Vietnamese copy.

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| R1 `BackdropFilter` cost (each one adds a save layer and blurs everything behind it), worse on low-end Android/Impeller and near a playing video texture | Jank while scrolling or playing | Blur budget of about 3 per screen (NFR2). `GlassCard` (no blur) for lists. `BackdropGroup` + `.grouped`. No blur over the video texture. Profile-mode check in item 12. The `blurSigma` token can be lowered globally |
| R2 Glass translucency lowers text contrast; terracotta `#C4695A` fails AA as text | Accessibility regression | Darker `primary` `#9E4A3A`; ratios recorded in ADR-0006 and spot-checked manually (no automated contrast test, per Q6); tint opacity at least about 55%; scrim behind overlays on video |
| R3 Route change (`/` → Home, Import → `/clip`) breaks existing tests | Red suite | Items 3 and 9 make reference fixes only; the `/clip/lesson` path is unchanged; there are no external deep links yet |
| R4 Flutter has no "Reduce Transparency" signal (only `highContrast`) | Users who rely on that setting still see blur | Fall back on `highContrastOf`; document in ADR-0006 |
| R5 Auto-pick on `/clip` + pop on cancel can misfire (for example a later cancel after "Choose another" while a clip is kept) | Unexpected exit from Import | Pop only for the **first** auto-pick ending `initial` with `clip == null`; checked manually in item 12 (no new flow test, Q6) |
| R6 The double-tap recognizer delays single taps by about 300 ms and can compete with the scrub bar | Laggy controls | The gesture layer covers only the video frame, not the control bar or scrub bar; no single-tap action on the video |
| R7 On Lesson, the 16:9 frame plus the controls must fit in the 40% cap; in landscape the frame becomes small | Tiny video in landscape | The frame takes `min(width, (cap − controls height) × 16/9)`; manual check in landscape at text scale 2.0 |
| R8 No new automated tests for new core widgets (seek clamp, frame, glass) | Regressions are caught later | Pure, small functions; code review against spec; manual matrix in item 12; tests can be added in TASK-006 or later |
| R9 Home shows only an empty state until TASK-006 | The product owner may see the feature as unfinished | Stated in spec FR7 and Q1; the day-section widgets are reviewed in code and used by TASK-006 |
| R10 A large cross-cutting restyle touches almost every widget file | Merge conflicts between parallel UI agents | Strict file ownership per item (5/6 Import, 7 Lesson, 8 Home); shared registration files edited by one agent at a time |

## Verification
- Commands to run: `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` (existing suite only, after reference fixes), `flutter build apk --debug --dart-define-from-file=config/dev.json`.
- `grep -rn "0xFF3F51B5\|0xFFD32F2F\|0xFFEF9A9A" lib/` returns nothing (AC1).
- `git diff --stat main -- test/` shows only modified existing files, with no new test files (Q6).
- Manual verification: item 12 (screenshots in `docs/tasks/TASK-005/screenshots/`, results in `handoff.md`).
