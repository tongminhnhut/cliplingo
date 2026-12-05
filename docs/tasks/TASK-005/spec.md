# TASK-005: UI/UX redesign: Home screen, 16:9 player frame, ±10 s seek, liquid-glass style, warm terracotta palette

> Revision 2 (2026-12-05): the user resolved **Q1** (persistence is split into **TASK-006**; Home is presentation-only and always shows the empty state, with no fake data), **Q2** (fit with bars, no crop), **Q3** (buttons **and** double-tap on **both** players), **Q4** (the 16:9 frame **also applies to the Lesson screen**), **Q5** ("Choose a clip" on Home opens the picker directly), **Q6** (**no new automated tests**; only the reference fixes that keep the existing suite compiling and passing, as in TASK-002/003/004), **Q7** (no custom font) and **Q9** (dark mode is kept). Q8 (no mock-up) is a non-blocking note.
>
> Revision 1 (2026-12-05). This is a batch of UI/UX feedback from the product owner. Branch `feature/TASK-005-ui-redesign` (from `main`, after TASK-004 / PR #4 was merged).

## Goal
ClipLingo learners (Vietnamese speakers learning Mandarin from short clips) get a calmer, more modern app. It opens on a **Home** screen, which will later list the words they learned grouped by day, with "Choose a clip" at the bottom. The clip player always uses a fixed 16:9 landscape frame and can skip ±10 s with buttons or a double-tap. The whole UI moves to a warm cream and terracotta palette with a translucent "liquid glass" look. The product owner wants a better first impression, faster review of a clip's content, and a visual identity that follows the attached reference image.

### Feedback items (verbatim → interpretation)
| # | Product owner (vi) | Interpretation |
|---|---|---|
| F1 | "Ở màn hình Import Clip, khi user choose video từ gallery, dù video có type là landscape hay portrait thì cũng nên fix video ở khung 16:9 nghĩa là khung landscape." | The preview player always renders in a fixed 16:9 frame, whatever the clip's aspect ratio. Portrait clips are fitted with bars (Q2). The frame is also used on the Lesson screen (Q4). |
| F2 | "Ở media button thì nên apply thêm section tua nhanh +- 10s, hoặc user có thể double tap lên khung media bên phải để tăng 10s hoặc bên trái để giảm 10s" | Add skip-back/skip-forward 10 s buttons next to play/pause, and double-tap on the right/left half of the video to skip +10 s/−10 s, with a short indicator. Both players (Q3). |
| F3 | "Ở màn hình home nên hiện các section như list từ đã học theo từng ngày và button choose a clip nên ở cuối cùng" | A new Home start screen with day sections of learned words and a "Choose a clip" button pinned at the bottom. Storing the words is TASK-006 (Q1). In this task Home is presentation-only and shows the empty state. |
| F4 | "Update lại toàn bộ UI theo style liquid glass để đẹp và hiện đại hơn." | Restyle every screen with an iOS-26-like "liquid glass" look (translucent frosted surfaces, blur, subtle borders and highlights, soft depth), approximated in Material 3 Flutter with `BackdropFilter` and translucent fills, not an Apple API. |
| F5 | "App nên follow tone màu theo hình tôi đã gửi sẽ đẹp hơn" + `design/color-reference.jpg` | Replace the indigo seed theme with a warm palette from the reference: terracotta/dusty rose accent on a cream/blush background. The reference is an "english" logotype and is used **only** as a color/style reference (no rebrand, no English content). |

## Requirements
### Functional

**Palette and glass style (F4, F5)**
- **FR1 (palette):** `AppTheme` builds light and dark `ColorScheme`s from an explicit warm palette (see **Design → Palette**), replacing the `0xFF3F51B5` seed. Screens use only theme colors or theme-extension tokens. No hard-coded hex colors in feature widgets (`lesson_colors.dart`'s `0xFFD32F2F`/`0xFFEF9A9A` red is replaced by a palette token). Both light and dark themes are kept (Q9).
- **FR2 (glass surfaces):** Shared widgets in `lib/core/widgets/glass/` render the liquid-glass look:
  - `GlassSurface` uses real blur (`BackdropFilter` + `ImageFilter.blur`) with a translucent tint, a 1 dp light border, a soft top highlight gradient, a large corner radius and a soft shadow. Use it only on a few large, mostly static surfaces: app bar, bottom action bar, video control bar, dialogs.
  - `GlassCard` is "glass without blur": the same tint, border, highlight and radius, without `BackdropFilter`. Use it for repeated and list items (script lines, vocabulary card, Home day sections, info card).
  - `GlassBackground` is the warm gradient behind every `Scaffold`, so the glass has something to show through.
- **FR3 (component themes):** App bar (transparent or glass, no elevation tint), `FilledButton` / `OutlinedButton` / `TextButton` (pill or large radius, palette colors), `Card`, progress indicators and the video scrub bar (`VideoProgressColors`) follow the palette and glass tokens. The shared `EmptyView`, `ErrorView` and `LoadingView` adopt the new look.

**Home screen (F3)**
- **FR4 (start route):** The app opens on a new **Home** screen at `/`. The Import screen moves to `/clip` and the study screen stays at `/clip/lesson` (a sub-route of `/clip`). Back navigation goes Lesson → Import (same clip still selected, TASK-004 FR16) → Home.
- **FR5 (layout):** Home has a scrollable area for **day sections**, newest day first. Each section has a header ("Today", "Yesterday", or a localized date such as "3 December 2026") and lists that day's words as `word (pinyin): meaning` (same format as the lesson's "New words"). A **"Choose a clip"** button is pinned at the bottom of the screen in a glass bottom bar, always visible and never scrolled away.
- **FR6 (empty state):** With no learned words, Home shows an empty state above the pinned button: an icon and a message such as "Words from your lessons will appear here, grouped by day."
- **FR7 (data source) [Q1 resolved]:** Home has **no data source** in this task. The shipped Home **always shows the empty state** (FR6). No fake or sample data appears anywhere in the shipped app. The day-section widgets (FR5) are built now against pure-Dart entities passed into `HomeView`, so that TASK-006 can add a repository and Cubit without changing them.
- **FR8 (choose a clip from Home) [Q5 resolved]:** Tapping "Choose a clip" opens the **system video picker directly**. The Import route (`/clip`) is pushed with auto-pick, so the Import screen's own empty state is skipped. If the user cancels the picker before any clip was selected, the Import route closes and the user is back on Home. If a clip is picked, the Import screen shows it as today (preview, info, "Use this clip", "Choose another").

**Player frame (F1)**
- **FR9 (16:9 frame on Import):** On the Import screen, the preview video always renders in a frame with a fixed **16:9** aspect ratio, as wide as the content area allows. On wide or short viewports (landscape, tablets) the height is capped at about 50% of the viewport height, with the width following 16:9. The frame has rounded glass-style corners.
- **FR10 (fit inside the frame) [Q2 resolved]:** The video is **fitted, not cropped**. Portrait clips are pillarboxed (bars left and right) and clips wider than 16:9 are letterboxed (bars top and bottom). The bars use a dark, warm fill (palette `videoBackdrop` token). The whole picture stays visible, including burned-in subtitles.
- **FR11 (16:9 frame on Lesson) [Q4 resolved]:** The Lesson screen's video also uses the same fixed 16:9 frame with the same fit and bars (FR10). The existing cap still applies: the video area (frame + control row) takes at most about 40% of the viewport height (TASK-004 FR3). When the cap is reached (landscape), the frame shrinks and keeps 16:9, centered horizontally.

**Seek ±10 s (F2)**
- **FR12 (seek buttons):** A **"Back 10 seconds"** button sits left of play/pause and a **"Forward 10 seconds"** button sits right of it. Each has a ≥ 48×48 dp tap target, a tooltip and a semantics label. Icons are `Icons.replay_10` / `Icons.forward_10`.
- **FR13 (double-tap):** A double-tap on the **left half** of the video frame seeks −10 s, and on the **right half** seeks +10 s. Each double-tap shows a short indicator on that half (for example a translucent circle with "−10s" / "+10s") that fades out after about 600 ms. With `MediaQuery.disableAnimations`, the indicator appears and disappears without animation.
- **FR14 (seek rules):** The target is `position ± 10 s`, clamped to `[0, duration]`. Seeking keeps the play/pause state. When the clip has ended and is paused at the end, seeking backward works. Seek controls are shown and active only once the controller is initialized. Each double-tap in a row adds another ±10 s from the latest position.
- **FR15 (screens) [Q3 resolved]:** FR12–FR14 apply to **both** players: the Import preview (`ClipPreviewPlayer` / `ClipPlaybackControls`) and the Lesson player (`LessonVideoPlayer`). On the Lesson screen, seeking updates the highlighted script line through the existing `positionChanged` path (TASK-004 FR5). No Cubit change is needed.

**Restyle of existing screens (F4, F5)**
- **FR16 (Import screen):** The empty, picking, failure and selected states, `ClipInfoCard` and `ClipImportActions` use the glass components and the palette. Behavior and keys are unchanged (`ClipImportActions.useClipButtonKey`, `chooseAnotherButtonKey`, `ClipPlaybackControls.playPauseButtonKey`, `EmptyView.actionButtonKey`, `ErrorView.retryButtonKey`).
- **FR17 (Lesson screen):** The script line tiles, the active-line marker (tint + leading bar + "Current line" semantics, TASK-004 NFR7), the "New words" card, the failure banner, the loading and generating views and the video area use the glass components and the palette. The hanzi and vocabulary accent moves from red to the palette's accent token. Behavior is unchanged.

### Non-functional
- **NFR1 (contrast / accessibility):** All text meets WCAG 2.1 AA: **≥ 4.5:1** for normal text, **≥ 3:1** for large text (≥ 18 pt, or ≥ 14 pt bold) and for meaningful icons and control boundaries. This applies to light and dark themes and is measured against the **composited** glass background (tint over gradient), not the tint alone. The reference terracotta `#C4695A` is only **2.92:1** on the reference cream `#EEDFD3` and **3.81:1** on white, so it **must not be used for text or as a control's only boundary**. Text and button fills use the darker `primary` `#9E4A3A` (see Design). Controls drawn over the video (the double-tap indicator, any overlay) sit on a dark scrim so they stay ≥ 3:1 on any frame.
- **NFR2 (blur performance):** Use at most about **3 `BackdropFilter`s** on screen at a time. Never use one per list item: the Lesson script (≤ ~80 non-lazy lines, TASK-004 A10) and the Home day sections use `GlassCard` without blur. When several blurred surfaces are on screen together, wrap them in a `BackdropGroup` and use `BackdropFilter.grouped`. The blur sigma is a theme token (default about 20–24). There is no blur directly over the video texture. Scrolling the Lesson script while the video plays and scrolling Home must show no visible jank on a mid-range Android device in profile mode (DevTools frame chart: UI and raster threads mostly under 16 ms).
- **NFR3 (reduced transparency / high contrast):** When `MediaQuery.highContrastOf(context)` is true, glass surfaces fall back to opaque surface colors with a solid border and no blur. Flutter has no direct "Reduce Transparency" flag; see risk R4.
- **NFR4 (layout):** No overflow at text scale 2.0, in portrait and landscape, on any screen (TASK-001 NFR6, TASK-004 NFR7). The pinned bottom bar on Home respects the safe area and never covers content: the list gets matching bottom padding. Tap targets stay ≥ 48 dp.
- **NFR5 (motion):** The double-tap indicator, any glass transitions and auto-scroll respect `MediaQuery.disableAnimations`.
- **NFR6 (localization):** New UI strings (seek labels, indicator text, Home empty message, day headers) go in `app_en.arb` and `app_vi.arb`. Dates use the `intl` `DateFormat` for the current locale and the device's local time zone.
- **NFR7 (architecture):** Follows `project-conventions`. The glass widgets, palette tokens and shared video widgets (16:9 frame, seek buttons, double-tap layer, seek clamp helper) live in `lib/core/`, so both features can use them without importing each other (ADR-0004/0005 feature isolation). The seek logic stays in the widget layer (the View owns `VideoPlayerController`, TASK-004 NFR1). The clamp is a pure function. The new `home` feature follows the feature-first layout.
- **NFR8 (no new packages):** The glass effect uses only Flutter SDK APIs (`BackdropFilter`, `ImageFilter`, `BackdropGroup`, gradients). No `glassmorphism` / `liquid_glass` packages and no font packages (Q7). Persistence packages belong to TASK-006 (Q1).
- **NFR9 (tests) [Q6 resolved]:** **No new automated tests are written in this task** (user instruction, same as TASK-002/003/004). The existing `flutter test` suite must still compile and pass. Test files broken by the route and widget changes (`test/app/app_test.dart`, `test/app/router_test.dart`, `test/features/clip_import/presentation/pages/clip_import_view_test.dart`, `clip_import_flow_test.dart`, `test/features/clip_import/presentation/widgets/clip_preview_player_test.dart`) get **only the reference fixes** needed to compile and pass. No new test cases or files are added. Acceptance is checked by code review and the manual verification pass (plan item 12).

### Out of scope
- **Persistence and "learned words" history → TASK-006 (Q1).** This covers the database, deciding what "learned" means, recording words when a lesson completes, `HomeCubit` / `LearnedWordsRepository`, deduplication and history of clips or lessons.
- **Writing or extending automated tests (Q6).** There is no new unit, widget or golden test, and no contrast test. Existing tests get reference fixes only.
- Re-opening a past lesson from Home, review/flashcard modes, search, deleting words, streaks or statistics.
- A literal Apple Liquid Glass API, Cupertino widgets, refraction/lensing shaders (`FragmentShader`), or motion-reactive specular highlights.
- A custom or serif font (Q7), and any rebrand (app name, icon, splash). The reference image is a color reference only.
- Filling the letterbox bars with a blurred copy of the video (Q2 enhancement, not included). Also excluded: tap-a-line-to-seek (TASK-004 Q7), playback speed, line loop and a fullscreen player.
- Any change to transcription or lesson generation, prompts or API calls.

## Acceptance criteria
Verified by code review and the manual verification pass (plan item 12), not by new automated tests (Q6).

**Palette and glass**
- **AC1 (palette)** — Given the app in light mode, when any screen is shown, then the scaffold background is the cream gradient, primary actions are terracotta `#9E4A3A` with white text, and no indigo seed colors remain. `grep` for `0xFF3F51B5`, `0xFFD32F2F` and `0xFFEF9A9A` in `lib/` returns nothing.
- **AC2 (dark mode)** — Given the device is in dark mode, when any screen is shown, then the dark palette is used (warm near-black background, light terracotta `#E8A595` primary) and every text color meets NFR1.
- **AC3 (contrast)** — Given the final palette tokens, when the reviewer checks every text/background pair in the "Palette" table (both themes) with a WCAG contrast calculator, then each normal-text pair is ≥ 4.5:1 and each large-text/icon-only pair is ≥ 3:1. The architect records the final ratios in ADR-0006.
- **AC4 (blur budget)** — Given the Lesson screen with a ~40-line script while the video plays, when the user scrolls the script, then no script line, vocabulary item or Home day section builds a `BackdropFilter` (code review: `GlassCard` only), at most ~3 blurred surfaces are on screen, and the profile-mode check shows no visible jank.
- **AC5 (high contrast)** — Given high contrast is on (iOS "Increase Contrast"), when a `GlassSurface` is shown, then it renders opaque with no blur.

**Home**
- **AC6 (start)** — Given a fresh launch, when the app opens, then the Home screen is shown at `/` with the "Choose a clip" button pinned at the bottom.
- **AC7 (empty)** — Given the app in this task (no data source, FR7), when Home is shown, then the empty-state icon and message are shown above the pinned button, with no overflow at text scale 2.0 in portrait and landscape, and no sample words appear.
- **AC8 (day sections, code review)** — Given `HomeView` receives a non-empty `days` list, then it renders one section per day, newest first, with headers "Today" / "Yesterday" / a localized date, each word as `word (pinyin): meaning`, and bottom padding so the last word is never hidden by the pinned bar. In this task this is checked by code review only: production never passes data (FR7), and TASK-006 will exercise it with real data.
- **AC9 (choose from Home)** — Given Home, when the user taps "Choose a clip", then the system picker opens immediately (no intermediate Import empty state). When a valid clip is picked, the Import screen shows its preview in the 16:9 frame.
- **AC10 (cancel from Home, unhappy)** — Given Home, when the user taps "Choose a clip" and cancels the picker, then the app is back on Home with no error and no Import empty state left in the back stack.
- **AC11 (picker failure, unhappy)** — Given Home, when the user taps "Choose a clip" and the picker fails (for example permission denied), then the Import screen shows the existing `ErrorView` with its message and "Try again", and back returns to Home.
- **AC12 (back stack)** — Given the Lesson screen opened from Import, when the user goes back twice, then they first see Import with the same clip selected, then Home.

**16:9 frame**
- **AC13 (portrait clip, Import)** — Given a 9:16 portrait clip is picked, when the preview is ready, then the frame is 16:9 (width = content width, height = width × 9/16 in portrait), the whole video is visible and centered between dark side bars, and nothing is cropped.
- **AC14 (other ratios)** — Given a 16:9 clip, then it fills the frame exactly. Given a 2.39:1 clip, then it is letterboxed top and bottom in the same 16:9 frame.
- **AC15 (device landscape, Import)** — Given the device is in landscape, when a clip is previewed, then the frame height is ≤ ~50% of the viewport height, the frame keeps 16:9, and the screen scrolls without overflow at text scale 2.0.
- **AC16 (loading/failed, Import)** — Given the clip is still initializing or fails to initialize, then the TASK-001 spinner or `UnplayableClipFailure` behavior is unchanged (an over-limit clip is never briefly shown, ADR-0002).
- **AC17 (Lesson frame)** — Given a 9:16 clip on the Lesson screen, then the video shows inside a 16:9 frame with side bars, and the video area (frame + controls) takes ≤ ~40% of the viewport height in portrait and landscape. The script below keeps scrolling and syncing as before. Given the clip is unavailable, then the existing "Video unavailable" placeholder is shown (no empty frame).

**Seek ±10 s** (each on the Import preview and on the Lesson player)
- **AC18 (button forward)** — Given a 60 s clip at 0:20, when the user taps "Forward 10 seconds", then the position becomes 0:30 and the play/pause state is unchanged.
- **AC19 (button back)** — Given the clip at 0:20, when the user taps "Back 10 seconds", then the position becomes 0:10.
- **AC20 (clamp, unhappy)** — Given the clip at 0:04, when the user seeks back, then the position becomes 0:00. Given the clip at 0:55 of 60 s, when the user seeks forward, then the position becomes 1:00 (the end) and no error occurs.
- **AC21 (double-tap)** — Given the clip at 0:20, when the user double-taps the right half of the video, then the position becomes 0:30 and a "+10s" indicator appears on the right half and disappears within about 1 s. A double-tap on the left half gives 0:10 and "−10s" on the left. A single tap does nothing new.
- **AC22 (repeated double-tap)** — Given the clip at 0:20, when the user double-taps the right half twice in a row, then the position becomes 0:40.
- **AC23 (not ready, unhappy)** — Given the controller is not initialized (spinner) or the Lesson video is unavailable, then no seek buttons are shown and double-taps do nothing.
- **AC24 (lesson sync)** — Given the Lesson script is ready and line 3 is active, when the user seeks −10 s, then the line matching the new position is highlighted and scrolled into view within one position update (TASK-004 AC6).
- **AC25 (accessibility)** — Given TalkBack/VoiceOver is on, when focus moves over the controls, then "Back 10 seconds", "Play"/"Pause" and "Forward 10 seconds" are announced and can be activated without the gesture.

**Regression**
- **AC26** — Given the existing flows (pick → preview → "Use this clip" → Lesson transcribe → generate → synced script, and every failure path of TASK-001..004), when run after the restyle, then their behavior and the existing widget keys are unchanged. `dart format --set-exit-if-changed lib test`, `flutter analyze` and `flutter test` pass, with only reference fixes to existing tests.

## Affected code
| Path | Status | Note |
|---|---|---|
| `lib/core/theme/app_theme.dart` | changed | Explicit light/dark `ColorScheme` from the palette instead of `fromSeed(0xFF3F51B5)`; component themes (AppBar, buttons, Card, progress); registers the `GlassTokens` extension; `Spacing` kept (may add radius constants) |
| `lib/core/theme/app_palette.dart` | new | Raw light/dark palette constants used by `AppTheme` |
| `lib/core/theme/glass_tokens.dart` | new | `ThemeExtension<GlassTokens>`: tint, border, highlight gradient, blur sigma, radius, shadow, `brand`, `accent` (replaces `lessonAccentColor`), `videoBackdrop`, background gradient |
| `lib/core/widgets/glass/glass_surface.dart`, `glass_card.dart`, `glass_background.dart`, `glass_bottom_bar.dart` | new | FR2, NFR2, NFR3 |
| `lib/core/widgets/empty_view.dart`, `error_view.dart`, `loading_view.dart` | changed | Restyle only; keys `EmptyView.actionButtonKey` and `ErrorView.retryButtonKey` unchanged |
| `lib/core/widgets/video/fixed_aspect_video_frame.dart` | new | 16:9 frame: `FittedBox(fit: BoxFit.contain)` + `videoBackdrop` fill (FR9–FR11) |
| `lib/core/widgets/video/video_seek.dart` | new | `kSeekStep`, pure `clampSeekTarget(...)`, `seekBy(controller, delta)` |
| `lib/core/widgets/video/seek_buttons.dart` | new | Back/forward 10 s `IconButton`s with keys, tooltips and semantics (FR12) |
| `lib/core/widgets/video/double_tap_seek_layer.dart` | new | Left/right halves with `onDoubleTap` and a fading indicator (FR13) |
| `lib/app/app_routes.dart` | changed | `home = '/'`, `importClip = '/clip'`, `clipLesson = '/clip/lesson'` (path unchanged), `clipLessonSegment = 'lesson'` |
| `lib/app/router.dart` | changed | `/` → `HomePage`; `/clip` → `ClipImportPage(autoPick: true)` with the `lesson` sub-route (same `extra` mapping); default `initialLocation` becomes `AppRoutes.home` |
| `lib/app/app.dart` | reused (maybe changed) | Theme getters unchanged; changes only if a builder-level `GlassBackground` is chosen |
| `lib/features/home/domain/entities/learned_words_day.dart` | new | Pure `LearnedWordsDay { DateTime day; List<LearnedWord> words }` and `LearnedWord { word, pinyin, meaning }` (own entities, no import from `lesson`) |
| `lib/features/home/presentation/pages/home_page.dart` | new | `HomePage` (no Cubit, passes `days: const []`, FR7) + `HomeView({required days, required onChooseClip})` |
| `lib/features/home/presentation/widgets/home_day_section.dart`, `home_word_tile.dart`, `home_empty.dart`, `home_choose_clip_bar.dart` | new | FR5, FR6; day header helper (Today/Yesterday/date) |
| `lib/features/clip_import/presentation/pages/clip_import_page.dart` | changed | `autoPick` flag: calls `pickClip()` once on create; `BlocListener` pops back to Home when that first pick ends in `initial` with no clip (FR8); glass scaffold |
| `lib/features/clip_import/presentation/widgets/clip_preview_player.dart` | changed | Video inside `FixedAspectVideoFrame` (16:9) + `DoubleTapSeekLayer`; "showVideo false → spinner" guard kept |
| `lib/features/clip_import/presentation/widgets/clip_playback_controls.dart` | changed | Seek buttons around play/pause; themed scrub colors; `playPauseButtonKey` kept |
| `lib/features/clip_import/presentation/widgets/clip_import_selected.dart`, `clip_info_card.dart`, `clip_import_actions.dart`, `clip_import_empty.dart` | changed | Restyle (`GlassCard`, buttons) |
| `lib/features/clip_import/presentation/cubit/*` | reused, unchanged | Auto-pick and pop are UI-level; `pickClip` already restores `initial` on cancel with no clip |
| `lib/features/lesson/presentation/widgets/lesson_video_player.dart` | changed | Video inside `FixedAspectVideoFrame` (FR11) + `DoubleTapSeekLayer`; `_LessonPlaybackControls` gains seek buttons; glass control bar; restyled "Video unavailable" |
| `lib/features/lesson/presentation/widgets/lesson_colors.dart` | changed or deleted | Accent comes from `GlassTokens.accent` (FR1) |
| `lib/features/lesson/presentation/widgets/lesson_line_tile.dart`, `lesson_vocab_section.dart`, `lesson_failure_banner.dart`, `lesson_loading_view.dart`, `lesson_script_view.dart` | changed | Restyle with `GlassCard` (no blur, NFR2) |
| `lib/features/lesson/presentation/pages/lesson_page.dart` | changed | `GlassBackground`; the 40% cap is kept around the 16:9 frame + controls (FR11) |
| `lib/features/lesson/presentation/cubit/*`, `domain/**`, `data/**` | reused, unchanged | Seeking already flows through `positionChanged` |
| `lib/l10n/arb/app_en.arb`, `app_vi.arb` | changed | New keys, see plan "Interfaces" |
| `test/app/app_test.dart` | changed (reference fixes only) | App now boots to `HomePage` (was `ClipImportPage` + `EmptyView`). No new cases |
| `test/app/router_test.dart` | changed (reference fixes only) | `/` → `HomePage`; the existing import-route case moves to `/clip`; `/clip/lesson` cases kept. No new cases |
| `test/features/clip_import/presentation/pages/clip_import_view_test.dart`, `clip_import_flow_test.dart` | changed (reference fixes only, if needed) | Start route `/clip`; `autoPick` defaults to false so view tests should keep passing. No new cases |
| `test/features/clip_import/presentation/widgets/clip_preview_player_test.dart` | changed (reference fixes only, if needed) | Existing finders (`VideoPlayer`, `ClipPlaybackControls`, `playPauseButtonKey`) must still match. No new cases |
| `test/core/**`, `test/features/home/**`, `test/features/lesson/**` | not created | No new tests (Q6) |
| `docs/adr/0006-design-system-glass-and-palette.md` | new | Palette + final contrast ratios, glass tokens, blur budget, high-contrast fallback, shared video widgets in `core/`, persistence deferred to TASK-006 |

Patterns to copy: `ClipPreviewPlayer` / `LessonView` controller ownership and `controllerFactory` injection; `EmptyView` / `ErrorView` keys; `LessonVocabSection._VocabLine` for the `word (pinyin): meaning` rich text; `Spacing` constants; `MediaQuery.disableAnimationsOf` usage in `lesson_script_view.dart`.

## API contract (if any)
None. No network calls change. TASK-006 will define the local persistence contract.

## Design
- **Color reference:** `docs/tasks/TASK-005/design/color-reference.jpg`, a terracotta serif "english" wordmark on a cream/blush background. It is used **only** as a color and mood reference (F5). No font change (Q7).
- **Current UI (before):** `docs/tasks/TASK-004/screenshots/lesson_synced_mov.png` (indigo seed, red hanzi, portrait clip rendered tall and narrow).
- **Content-style reference (line layout still valid):** `docs/tasks/TASK-003/design/reference-1.jpg`.
- **No Figma or mock-ups** for Home, the glass components or the seek indicator (Q8, non-blocking). The layout notes below are the design. Screenshots from plan item 12 are used for the product owner's sign-off.

### Palette (FR1, NFR1)
Sampled from the reference: background ≈ `#EEDFD3`, wordmark ≈ `#C4695A`. Ratios are computed with the WCAG 2.1 formula.

| Role (`ColorScheme`) | Light | Dark | Notes / contrast |
|---|---|---|---|
| `primary` | `#9E4A3A` deep terracotta | `#E8A595` light terracotta | Light: 5.28:1 on `#F7EFE8`, but only 4.13:1 on `#EEDFD3`, so primary-colored text sits on the lighter surface, not on the raw reference cream. Dark: 8.6:1 on `#1F1715` |
| `onPrimary` | `#FFFFFF` | `#5A1E14` | 6.01:1 / 6.28:1 |
| brand accent (`GlassTokens.brand`) | `#C4695A` (reference) | `#C4695A` | **Decorative only** (gradients, glows). 2.92:1 on cream, so never use it for text or as a control's only boundary |
| `primaryContainer` / `onPrimaryContainer` | `#F3D3C9` / `#5A1E14` | `#7A3426` / `#FFDAD3` | 9.18:1 / 6.91:1. Active-line tint. The hanzi accent `#9E4A3A` on it is 4.28:1, acceptable only because hanzi is large bold text (≥ 3:1) |
| `surface` | `#F7EFE8` | `#2A201D` | Glass tint base |
| Background gradient (`GlassBackground`) | `#F7EFE8` → `#EEDFD3` (+ faint `#C4695A` glow at ~8%) | `#1F1715` → `#2A201D` | |
| `onSurface` | `#3B2A26` | `#F2E6DF` | 10.4:1 on `#EEDFD3` / 14.4:1 on `#1F1715` |
| `onSurfaceVariant` | `#6E5B55` | `#C9B5AD` | 4.9:1 on `#EEDFD3` / 8.98:1 on `#1F1715` (pinyin, secondary text) |
| `error` | `#B3261E` | `#F2B8B5` | 5.75:1 / 10.32:1 |
| `GlassTokens.accent` (hanzi, vocab word) | `#9E4A3A` | `#E8A595` | Replaces red `#D32F2F` / `#EF9A9A` |
| `GlassTokens.videoBackdrop` | `#1F1715` | `#000000` | Letterbox/pillarbox fill |
| Glass tint | white @ ~55–65% | `#2A201D` @ ~55–65% | Border: white @ ~50% (light) / white @ ~12% (dark). Top highlight: white @ 40% → 0% |

The architect may tune the exact hex values, but every pair must still pass AC3. The final ratios are recorded in ADR-0006.

### Layout notes
- **Home:** transparent app bar titled "ClipLingo" (`appTitle`). The body is the empty state for now (FR7). With data, it would be a list of `GlassCard` day sections (header + word lines). At the bottom is a `GlassBottomBar` (blurred, safe-area aware) with a full-width `FilledButton` "Choose a clip" (`Icons.video_library_outlined`).
- **Import (selected):** a rounded 16:9 frame (radius ~20) → the scrub bar, then a glass control row `[⟲10] [▶/❚❚] [10⟳]  0:05 / 1:30` → `GlassCard` info → actions.
- **Lesson:** a rounded 16:9 frame inside the ≤ 40% video area → control row `[⟲10] [▶] [10⟳] [—— scrub ——]` → script lines as `GlassCard`s (the active line gets a `primaryContainer` tint + a 4 dp `primary` leading bar) → "New words" `GlassCard`.
- **Double-tap indicator:** a translucent dark half-circle on the tapped side, with `Icons.fast_rewind`/`fast_forward` and "−10s"/"+10s" in white, fading out after ~600 ms.

## Assumptions
- **A1 [Q1 resolved]:** Persistence is **TASK-006**. TASK-005 ships Home with the empty state only, with no fake data. TASK-006 decides what "learned" means and the deduplication rules, adds a local DB (suggested `drift`), records words, and adds `HomeCubit` + `LearnedWordsRepository` that feed `HomeView.days`.
- **A2 [Q2 resolved]:** Clips are fitted with bars, not cropped. Chinese short clips often have burned-in subtitles near the bottom, and a 16:9 center-crop of a 9:16 clip keeps only about 32% of its height.
- **A3 [Q3 resolved]:** Buttons and double-tap on both players. The buttons are the accessible alternative to the gesture.
- **A4 [Q4 resolved]:** The 16:9 frame is used on both the Import and Lesson screens. On Lesson, portrait clips get smaller (about 26% of a phone's height instead of about 40%), which leaves more room for the script.
- **A5 [Q5 resolved]:** Home → "Choose a clip" pushes `/clip` with auto-pick, so the picker opens directly. Cancelling the first pick with no clip pops back to Home.
- **A6:** Learned-word dates (used from TASK-006 on) use the device's local time zone and calendar day.
- **A7 [Q9 resolved]:** Dark mode stays, with the derived warm-dark palette.
- **A8:** The Home app bar title is the app name ("ClipLingo", existing `appTitle` key).
- **A9 [Q6 resolved]:** No new automated tests. Existing tests get reference fixes only. Acceptance is checked by code review and manual verification.
- **A10 [Q7 resolved]:** No custom font. The default Material typography is kept, with palette colors.

## Open questions
- [x] **Q1 (persistence scope):** Split into **TASK-006**. Home in TASK-005 is presentation-only and always shows the empty state, with no fake data (user, 2026-12-05). Questions carried to TASK-006: (a) what counts as "learned" (suggested: every vocabulary entry of a lesson that reached `ready`); (b) deduplication (suggested: one entry per word per day, plus the first-learned date); (c) storage package (suggested `drift`; alternatives `sqflite`, `hive_ce`; `isar` is unmaintained); (d) whether to store the clip/lesson so past lessons can be reopened without re-transcribing (TASK-003 Q3).
- [x] **Q2 (portrait clip in 16:9):** Fit with bars, no crop (user, 2026-12-05). A blurred-video backdrop in the bars is not included.
- [x] **Q3 (seek scope):** Buttons **and** double-tap, on **both** players (user, 2026-12-05).
- [x] **Q4 (16:9 on Lesson):** Yes, the Lesson player also uses the 16:9 frame and keeps the ≤ 40% height cap (user, 2026-12-05).
- [x] **Q5 (Home → choose flow):** Open the picker directly and skip the Import empty state (user, 2026-12-05).
- [x] **Q6 (tests):** No new automated tests. Only the reference fixes needed to keep the existing suite compiling and passing (user, 2026-12-05).
- [x] **Q7 (typography):** No custom or serif font (user, 2026-12-05).
- [ ] **Q8 (design mock-ups, non-blocking note):** There is no Figma or mock-up for Home, the glass components or the seek indicator. Implementation follows "Design → Layout notes", and the screenshots from plan item 12 are used for sign-off.
- [x] **Q9 (dark mode):** Kept, with the derived warm-dark palette (user, 2026-12-05).
