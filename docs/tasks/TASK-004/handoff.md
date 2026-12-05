# Handoff — TASK-004

## 1. architect — 2026-12-05
**Status:** DONE
**Plan items:** #1
**Files changed:**
- `git mv` features/transcription → features/lesson: `data/datasources/transcription_api.dart`, `data/models/transcription_response_dto.dart`, `data/repositories/transcription_repository_impl.dart`, `domain/repositories/transcription_repository.dart` (all changed)
- deleted: `lib/features/transcription/**` (presentation, `transcript.dart`, README, folder), `lib/features/lesson/domain/entities/lesson_sentence.dart`
- renamed: `lesson_sentence_card.dart` → `lesson_line_tile.dart`, `lesson_content_view.dart` → `lesson_script_view.dart`
- lib/features/lesson/domain/entities/transcript_segment.dart, timed_transcript.dart, lesson_line.dart (new, **complete**); clip_lesson.dart (changed, complete)
- lib/features/lesson/domain/active_line.dart (new, stub)
- lib/features/lesson/domain/repositories/lesson_repository.dart, transcription_repository.dart (new signatures)
- lib/features/lesson/data/datasources/lesson_api.dart, lesson_prompt.dart (TODO only); data/models/clip_lesson_dto.dart; data/repositories/lesson_repository_impl.dart
- lib/features/lesson/presentation/cubit/lesson_cubit.dart (skeleton), lesson_state.dart (**complete**)
- lib/features/lesson/presentation/pages/lesson_page.dart (skeleton); widgets/lesson_video_player.dart (now stateless, complete), lesson_line_tile.dart, lesson_script_view.dart (stub), lesson_failure_banner.dart (new, stub), lesson_loading_view.dart (message param, complete)
- lib/features/lesson/README.md (rewritten)
- lib/app/app_routes.dart, router.dart, di.dart; lib/features/clip_import/presentation/pages/clip_import_page.dart
- lib/core/error/failure.dart, failure_message.dart (`MissingTranscriptFailure` deleted)
- lib/l10n/arb/app_en.arb, app_vi.arb (removed `transcriptTitle`, `transcriptLearnButton`, `errorMissingTranscript`; renamed `transcriptLoadingMessage` → `lessonTranscribingMessage`, `transcriptEmptyMessage` → `lessonNoSpeechMessage`, same text)
- test/app/router_test.dart, test/features/clip_import/presentation/pages/clip_import_flow_test.dart, test/features/clip_import/presentation/pages/clip_import_view_test.dart (reference fixes only)
- docs/adr/0005-synced-study-screen.md (new); docs/adr/0003-…, 0004-… (status line only)

**Contracts for the next agent:** exactly plan.md "Interfaces agreed between layers", with these concrete details from the code:
```dart
// Already complete — use, don't redefine:
// TranscriptSegment, TimedTranscript (re-exports transcript_segment.dart), LessonLine (+ LessonLine.fromSegment, isAligned),
// ClipLesson (lines, vocabulary, alignedCount, hasVocabulary; re-exports lesson_line.dart + vocab_entry.dart), kMaxVocabEntries.
// LessonState (all fields, canRetry, hasScript, copyWith) — complete in lesson_state.dart.

// Stubs (throw UnimplementedError, marked TODO(<agent>): plan item #N):
int? activeLineIndexAt(List<LessonLine> lines, Duration position);           // logic #4
Future<void> LessonCubit.load(); Future<void> retry(); void positionChanged(Duration);  // logic #4 (close() done)
TimedTranscript TranscriptionResponseDtoMapper.toEntity();                    // api #2
static String TranscriptionRepositoryImpl._uploadFileNameFor(String path);   // api #2
static String LessonApi._userContentFor(List<TranscriptSegment> segments);   // api #3
ClipLesson ClipLessonDtoMapper.toEntity(List<TranscriptSegment> source);     // api #3
List<VocabEntry> ClipLessonDtoMapper.cleanVocabulary();                      // DONE (TASK-003 FR10 logic, reuse it in toEntity)

// Data constants (in place):
const Map<String, String> kTranscriptionUploadExtensions = {'mp4': 'mp4', 'webm': 'webm', 'mov': 'mp4', 'm4v': 'mp4'};
const double kNoSpeechProbThreshold = 0.6;
const double kMinAvgLogprob = -1;   // written as -1 (very_good_analysis prefer_int_literals); value == -1.0
// DTOs: TranscriptionResponseDto{text, duration, segments}, TranscriptionSegmentDto{id,start,end,text,avgLogprob('avg_logprob'),noSpeechProb('no_speech_prob')},
//       ClipLessonDto{segments, vocabulary}, SegmentLessonDto{id,pinyin,translation}, VocabEntryDto — fields + fromJson done, build_runner run.

// Presentation:
typedef LessonVideoControllerFactory = VideoPlayerController Function(String path); // lesson_video_player.dart
VideoPlayerController defaultLessonVideoControllerFactory(String path);  // NEW public top-level default (was private)
const LessonVideoPlayer({required VideoPlayerController? controller, required bool unavailable}); // stateless, complete
const LessonLoadingView({required String message});                       // complete
const LessonFailureBanner({required String message, required VoidCallback? onRetry}); // stub
const LessonScriptView({required lines, required activeIndex, required vocabulary, required status, Failure? failure, VoidCallback? onRetry}); // stub
const LessonLineTile({required LessonLine line, required bool isActive}); // TASK-003 card adapted to LessonLine; active style TODO
```
**Checks:** `flutter pub get` ✅ · `flutter gen-l10n` ✅ · `dart run build_runner build --delete-conflicting-outputs` ✅ · `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues · `flutter test` ✅ 102 passed · AC24 grep over `lib test` ✅ (only hits are history in ADR-0003/0004). `flutter build apk` not run.

**Notes for api-developer (#2, #3, #7):**
- #2: `TranscriptionApi.transcribe` already takes `required String uploadFileName` and uses it as the multipart filename; add `'response_format': 'verbose_json'` (TODO in place). Implement `TranscriptionResponseDtoMapper.toEntity()` (FR12 order in plan #2) and `_uploadFileNameFor`. The repository pre-check already uses `kTranscriptionUploadExtensions.containsKey`.
- #3: `LessonRepositoryImpl.generateLesson` already passes `segments` to the API, calls `toEntity(segments)` and throws `LessonFormatException` when `alignedCount == 0`. Still to do: the empty-input guard (TODO in place), `_userContentFor`, `ClipLessonDto.toEntity` (reuse `cleanVocabulary()`), and rewrite `kLessonSystemPrompt` / `kLessonJsonSchema` (still the TASK-003 versions).
- #7: `supported_clip_formats.dart` not touched (still `{mp4, mov, m4v}`); add `webm` and do the FilePicker check.
- Re-run build_runner if you change DTO fields.

**Notes for logic-developer (#4):**
- Implement `activeLineIndexAt` and the three Cubit methods. The fields `_transcriptionRepository`, `_lessonRepository`, `_clipPath` carry `// ignore: unused_field` lines with a TODO; remove the ignores (and their comment lines) once used. `_cancellation` is declared and cancelled in `close()`; assign a new signal per call. You'll need to keep the segments for a lesson-only retry (private field). `LessonState` is complete; don't change its public shape without a handoff note.

**Notes for ui-developer (#5, #6):**
- `LessonPage` provides the Cubit but does **not** call `load()` yet (TODO): calling a stub would throw in the existing router/flow tests. Add `unawaited(cubit.load())` once #4 lands. Existing tests then still pass: router_test paths don't exist (→ `ClipNotFoundFailure`, no network, "Video unavailable"), and the flow test registers stub repositories (empty transcript → `noSpeech`).
- `LessonView` is a `StatefulWidget` placeholder (AppBar + empty body). The old controller lifecycle code (init, lifecycle pause, dispose, init-error → unavailable, `File.existsSync` check) was removed from `LessonVideoPlayer`; move that logic into `_LessonViewState` (see git history of `lesson_video_player.dart`, commit `cdaa956`). `LessonVideoPlayer` is done and just renders.
- `LessonLineTile` still has the TASK-003 card body (pinyin/translation rows already hidden when blank); add the active/inactive styles. `LessonScriptView` and `LessonFailureBanner` are `SizedBox.shrink()` stubs.
- ARB: you own both files from now. `lessonLoadingMessage` is unused now (delete or reuse). Still to add: `lessonPreparingTranslations`, `lessonCurrentLine`; still to change: `errorUnsupportedClip`, `errorTranscriptionUnsupportedFormat` copy. Run `flutter gen-l10n` after edits.

**Notes for code-reviewer:**
- Test changes are reference fixes only. Besides the two files in plan #1f, `clip_import_view_test.dart` needed the same fix (its fake route used the literal `'/clip/transcript'`). In `router_test.dart` the transcript cases were repointed to `/clip/lesson`, and the `String` extra case listed in plan #1f was added (that is the only added case). `di_test.dart` needed no change.

**Blockers / questions:** none. New dependencies: none.

## 2. logic-developer — 2026-12-05 16:40
**Status:** DONE
**Plan items:** #4
**Files changed:**
- `lib/features/lesson/domain/active_line.dart` (implemented `activeLineIndexAt`: binary search for the largest `i` with `lines[i].start <= position`, else `null`)
- `lib/features/lesson/presentation/cubit/lesson_cubit.dart` (implemented `load()`, `retry()`, `positionChanged()`; added private `_runPipeline(clipPath)` and `_runLesson(segments)` helpers, `_segments` and `_lastPosition` fields)
- `lib/features/lesson/presentation/cubit/lesson_state.dart` — unchanged (architect's version was already complete; used as-is)

**Contracts for the next agent:**
```dart
// lib/features/lesson/domain/active_line.dart — implemented, O(log n), no change needed.
int? activeLineIndexAt(List<LessonLine> lines, Duration position);

// lib/features/lesson/presentation/cubit/lesson_cubit.dart — implemented exactly per plan.md "Interfaces":
class LessonCubit extends Cubit<LessonState> {
  LessonCubit({required TranscriptionRepository transcriptionRepository,
      required LessonRepository lessonRepository, required String? clipPath});
  Future<void> load();                     // only from LessonStatus.initial; clipPath null/blank -> transcriptionFailure(ClipNotFoundFailure), no call
  Future<void> retry();                    // transcriptionFailure (canRetry) -> full pipeline, lines cleared; lessonFailure -> lesson call only (no re-upload), via a kept _segments field; otherwise a no-op
  void positionChanged(Duration position); // emits only when activeLineIndexAt(state.lines, position) != state.activeIndex; no-op while state.lines is empty; stores the position even when lines is empty so the first `generating` emission seeds activeIndex correctly (spec R10)
  @override Future<void> close();          // cancels the in-flight CancellationSignal (unchanged, already done by architect)
}
// LessonState: unchanged from architect's version (status, lines, vocabulary, activeIndex, failure, hasScript, canRetry, copyWith).
// UI fields to drive snackbars/navigation: none — this screen has no snackbar or navigation side effect in its Cubit.
//   state.failure (set in transcriptionFailure/lessonFailure) + state.canRetry drive the "Try again" button/ErrorView/LessonFailureBanner in the UI (per spec FR9/FR10/A9); no BlocListener side effect needed beyond rendering state.
```
**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues found · `flutter test` ✅ 102 passed (no new test files written per task instruction; existing suite untouched and green).

**Notes for ui-developer (#5, #6):** `LessonPage` can now safely call `unawaited(cubit.load())` — `load()` and `retry()` are both re-entrant-safe (status changes synchronously, before the first `await`, so a second call in the same tick is ignored). `positionChanged` is cheap to call on every player tick (dedupes internally; emits at most once per index change, satisfying AC8/NFR2). No Cubit method performs navigation or shows a snackbar; everything needed to render every phase (transcribing/noSpeech/transcriptionFailure/generating/ready/lessonFailure) is in `LessonState`.

**Blockers / questions:** none.

## 3. api-developer — 2026-12-05 17:30
**Status:** DONE (items #2, #3), PARTIAL (item #7 — `.webm` picker check needs a real device)
**Plan items:** #2, #3, #7
**Files changed:**
- `lib/features/lesson/data/datasources/transcription_api.dart` (added `'response_format': 'verbose_json'` to the multipart body)
- `lib/features/lesson/data/models/transcription_response_dto.dart` (implemented `TranscriptionResponseDtoMapper.toEntity()`: FR12 cleaning in order — `segments == null` → `FormatException`; any segment with a null `start` → `FormatException` (AC16); drop blank-after-trim text; drop the silence heuristic (`noSpeechProb > 0.6 && avgLogprob < -1.0`, null = keep); clamp `start ≥ 0`, `end = max(end ?? start, start)`; stable sort by `start` (decorated with the original index as the tiebreaker, since `List.sort` is not guaranteed stable); re-index `0..n-1`; seconds → `Duration` via `(s * 1000).round()` ms)
- `lib/features/lesson/data/repositories/transcription_repository_impl.dart` (implemented `_uploadFileNameFor`: returns the original basename unchanged when the detected extension already equals the mapped upload extension (`mp4`, `webm` — preserves spec FR13 "original file name" verbatim, including case); for `mov`/`m4v` returns `<basename without ext>.mp4`)
- `lib/features/lesson/data/datasources/lesson_prompt.dart` (rewrote `kLessonSystemPrompt` for per-segment input/output with explicit "one entry per id, same id, never merge/split/reorder/skip, never rewrite hanzi" and prompt-injection wording per spec API contract §2 points 1–6; rewrote `kLessonJsonSchema` to `{segments:[{id,pinyin,translation}], vocabulary:[...]}` exactly as in the spec)
- `lib/features/lesson/data/datasources/lesson_api.dart` (implemented `_userContentFor`: `jsonEncode({'segments':[{'id': s.index, 'text': s.text}, ...]})`)
- `lib/features/lesson/data/models/clip_lesson_dto.dart` (implemented `ClipLessonDtoMapper.toEntity(source)`: builds a `byId` map from the DTO's `segments` with `putIfAbsent` so the **first** entry per id wins and later duplicates/unknown ids are ignored; one `LessonLine` per source segment, hanzi-only (`LessonLine.fromSegment`) when no DTO entry matches its id, otherwise `pinyin`/`translation` trimmed from the matching DTO; vocabulary via the existing `cleanVocabulary()`)
- `lib/features/lesson/data/repositories/lesson_repository_impl.dart` (added the empty-`segments` guard: `Err(LessonGenerationFailure())` with no API call)
- `lib/features/clip_import/domain/entities/supported_clip_formats.dart` (`supportedClipExtensions` now `{'mp4', 'mov', 'm4v', 'webm'}`)

**Contracts for the next agent:** no interface or signature changes — `TranscriptionRepository.transcribe`, `LessonRepository.generateLesson`, `TimedTranscript`, `TranscriptSegment`, `LessonLine`, `ClipLesson` are exactly as the architect left them (plan.md "Interfaces agreed between layers"). All data-layer stubs listed in handoff entry #1 under "api #2"/"api #3" are now implemented; nothing left in `data/` or `domain/repositories/` for this task.

**Checks:** `dart run build_runner build --delete-conflicting-outputs` ✅ (no DTO field/shape changes, re-run anyway) · `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues found · `flutter test` ✅ 102 passed (no new test files, per the no-TEST-item instruction for this task).

**Notes for ui-developer / code-reviewer:**
- Item #7's FilePicker check ("does Android's `FileType.video` filter expose `.webm`?") could not be run — no device/emulator in this environment. `supported_clip_formats.dart` and `clip_import_repository_impl_test.dart` both already accept `webm` at the code level (the existing repository test only asserts `mkv` stays rejected, which is unaffected); only the on-device picker-visibility check from plan item #7 is open. Flag this as **not done** in the PR description per plan item #8, alongside spec Q2 (mov/m4v Groq alias) and the rest of the manual pass — both need a real device/API key that this environment does not have.
- `kTranscriptionUploadExtensions['mov'] = 'mp4'` and `['m4v'] = 'mp4'` are unverified against the real Groq API (spec Q2); if the manual check in plan item #8 fails for either, remove it from the map and update the "unsupported format" copy before merge — no other code changes needed, the map is the single source of truth for both the pre-check and the upload filename.
- `kLessonSystemPrompt`/`kLessonJsonSchema` changed shape (`sentences` → `segments`, added `id`); this only affects the wire format inside `LessonApi`/`ClipLessonDto`, nothing UI-facing changed.

**Blockers / questions:** none that block merge-ready code. Two items need the principal developer's device/API-key access before merge (both already called out in plan item #8): the spec Q2 Groq mov/m4v check, and item #7's Android `.webm` picker-visibility check.

## 4. ui-developer — 2026-12-05 18:20
**Status:** DONE
**Plan items:** #5, #6
**Files changed:**
- `lib/features/lesson/presentation/pages/lesson_page.dart` (wired `unawaited(cubit.load())` in `LessonPage.build`; `_LessonViewState` now owns the `VideoPlayerController` lifecycle — create via `controllerFactory ?? defaultLessonVideoControllerFactory`, "Video unavailable" when `clipPath` is null/blank/missing or `initialize()` errors, `WidgetsBindingObserver` pauses on `paused`/`inactive`, disposes the controller and removes the listener in `dispose()`; a controller listener calls `cubit.positionChanged(controller.value.position)` on every tick; the phase area is an exhaustive `switch (state.status)` → `LessonLoadingView` / `EmptyView` / `ErrorView` / `LessonScriptView`)
- `lib/features/lesson/presentation/widgets/lesson_script_view.dart` (implemented: top slot — `generating` progress strip, `lessonFailure` → `LessonFailureBanner`, else nothing; non-lazy `SingleChildScrollView` + `Column` of `LessonLineTile` with one `GlobalKey` per index + `LessonVocabSection` appended only when `status == ready`; auto-scrolls via `Scrollable.ensureVisible(alignment: 0.3)` in `initState`/`didUpdateWidget` on `activeIndex` change, `Duration.zero` when `MediaQuery.disableAnimationsOf` is true)
- `lib/features/lesson/presentation/widgets/lesson_line_tile.dart` (active style: `primaryContainer` tint + 4 dp `primary` border via `RoundedRectangleBorder` + extra elevation + `Semantics(label: l10n.lessonCurrentLine)`; inactive hanzi at `accent.withValues(alpha: 0.6)`; pinyin/translation rows already hidden when blank)
- `lib/features/lesson/presentation/widgets/lesson_failure_banner.dart` (implemented: `Card` in `errorContainer`, error icon, message, `TextButton(l10n.actionTryAgain)` when `onRetry != null`)
- `lib/l10n/arb/app_en.arb`, `app_vi.arb`: deleted unused `lessonLoadingMessage`; added `lessonPreparingTranslations`, `lessonCurrentLine` (en + vi); updated `errorUnsupportedClip` and `errorTranscriptionUnsupportedFormat` copy to list MP4, MOV, M4V, WebM (en + vi)
- `docs/tasks/TASK-004/plan.md` (items #5, #6 → `DONE`)

**Note:** by the time I started, logic-developer (#4) and api-developer (#2, #3, #7) had already finished (handoff entries #2, #3) — `LessonCubit.load()`/`retry()`/`positionChanged()` were fully implemented, so `LessonPage` could safely call `load()` without the stub-`UnimplementedError` risk flagged in handoff entry #1. No "build against the interface and leave `load()` unwired" fallback was needed.

**Widgets created/reused:** created none new beyond the architect's skeletons (`LessonScriptView`, `LessonLineTile`, `LessonFailureBanner` were filled in, not newly created). Reused `lib/core/widgets/{empty_view,error_view}.dart` and `LessonLoadingView`/`LessonVideoPlayer`/`LessonVocabSection`/`lessonAccentColor` from TASK-003/architect's skeleton. No new shared widget was needed.

**Routes:** none added (the `/clip/lesson` route and its `extra` mapping were already wired by architect in item #1).

**ARB keys added/changed:** added `lessonPreparingTranslations`, `lessonCurrentLine`; deleted `lessonLoadingMessage` (unused after this rewrite); changed `errorUnsupportedClip`, `errorTranscriptionUnsupportedFormat` (en + vi). Ran `flutter gen-l10n` after editing both files.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues found · `flutter test` ✅ 102 passed (no new test files written, per NFR9/no-TEST-item for this task — `test/app/router_test.dart` and `test/features/clip_import/presentation/pages/clip_import_flow_test.dart` now exercise the real `LessonCubit.load()` pipeline end-to-end against stub/real repositories and still pass). AC24 grep (`TranscriptPage|TranscriptCubit|clipTranscript|ClipLessonArgs|MissingTranscriptFailure|features/transcription`) over `lib test` → only hit is a historical sentence in `lib/features/lesson/README.md` ("features/transcription was folded in here"), not code.

**Gaps vs. design / spec:**
- NFR2/R11 ("the script rebuilds only the lines whose active flag changed", e.g. per-tile `BlocSelector`) is **not** achieved: `LessonView`'s `BlocBuilder<LessonCubit, LessonState>` has no `buildWhen`, so every Cubit emission (including an `activeIndex`-only change) rebuilds the whole `LessonScriptView`, including every `LessonLineTile`'s `build()`. This was accepted because (a) `LessonLineTile` was fixed by the architect's interface as `{line, isActive}` constructor props (no `context.select` inside the tile, which the contract doesn't allow), and (b) A10 bounds the script to ≤ ~80 lines of cheap `Text`/`Card` widgets, so the rebuild cost is a `build()` call per tile, not a relayout/repaint storm (the Cubit itself still only *emits* on index change, per AC8, which code-reviewer can check directly in `lesson_cubit.dart`). Flagging for code-reviewer/principal developer in case stricter per-tile isolation is wanted later.
- Plan item #5's optional R3 mitigation (a 200 ms `Timer.periodic` polling `controller.position` if `video_player`'s ~500 ms update rate is visibly late) was **not added** — it can only be judged in a manual, on-device check (plan item #8), which this environment cannot run. If the manual pass finds visible lag, add the poller in `_LessonViewState` (the controller and its listener are already there; it would just add a periodic timer started on `play` and cancelled on `pause`/`dispose`).
- No widget tests were added for `LessonScriptView`/`LessonLineTile`/`LessonFailureBanner`/`LessonView`, per spec NFR9 (no TEST item, no test-engineer step for TASK-004). `test/features/lesson/**` stays empty, as planned.

**Blockers / questions:** none.

## 5. code-reviewer — 2026-12-05 19:00
**Status:** DONE (review round 1). Verdict: **REQUEST CHANGES**
**Plan items:** none owned (review step)
**Files changed:**
- docs/tasks/TASK-004/review.md (new, Round: 1)

**Contracts for the next agent:** no interface changes requested. All fixes are local to presentation widgets.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues · `flutter test` ✅ 102 passed (test diff = reference fixes + the one disclosed String-extra router case) · AC24 grep ✅ · scratch layout probe (not committed) → overflow reproduced, see M1.

**BLOCKER / MAJOR (must fix before merge):**
- 🟠 **M1: Phase area overflows in landscape (even at 1.0x) and at 2.0x text scale (NFR7 / AC25).** `lesson_page.dart:126-173`, `lesson_script_view.dart:97-104`. Owner: **ui-developer**. Fix: wrap the loading, empty and error phases in a `LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox(minHeight)` + `Center`; move `_TopSlot` inside the script's scroll view; optionally lower the video cap in landscape. Re-check 800×360 and 360×640 at 1.0x and 2.0x.

**MINOR (recommended in the same pass, owner ui-developer unless noted):** m1 inactive hanzi alpha 0.6 → ~2.7:1 contrast in light (use ~0.8) · m2 NFR2 per-line rebuild isolation not met (accept as a deviation or add a per-tile `BlocSelector`) · m3 re-run `ensureVisible` when lines change (generating→ready) · m4 `lesson_page.dart` (175) / `lesson_script_view.dart` (168) over ~150 lines; extract `_buildPhaseArea` into a widget · m5 full border vs the spec's leading bar · m6 no tests for the mappers, `activeLineIndexAt` and the Cubit (owner: test-engineer, follow-up ticket).

**Notes for ui-developer:** data, domain and Cubit need no changes. After the M1 fix, run format, analyze and test, then ask for review round 2.
**Blockers / questions:** none. Manual item 8 (Q2 Groq mov/m4v, Android `.webm` picker, device pass) is still required before merge.

## 6. ui-developer — 2026-12-05 (review round 1 fixes)
**Status:** DONE
**Plan items:** #5, #6 (fix pass against `review.md` round 1: M1 required; m1, m3, m5 fixed as "quick"; m2, m4, m6 left as disclosed trade-offs, per caller instruction)
**Files changed:**
- `lib/features/lesson/presentation/pages/lesson_page.dart` — **M1**: added a private `_ScrollableFill` widget (`LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox(minHeight: constraints.maxHeight)` + `Center`) and wrapped the `initial`/`transcribing` (`LessonLoadingView`), `noSpeech` (`EmptyView`) and `transcriptionFailure` (`ErrorView`) phases in it, so each can grow past the available height by scrolling instead of overflowing.
- `lib/features/lesson/presentation/widgets/lesson_script_view.dart` — **M1**: `_TopSlot` (the generating strip / `LessonFailureBanner`) moved from a fixed child of an outer `Column` to the first child inside the `SingleChildScrollView`'s `Column`; removed the outer `Column`/`Expanded` wrapper (the view's `build()` now returns the `SingleChildScrollView` directly), so the whole phase area below the video — top slot, lines, vocabulary — is one scrollable region that cannot overflow. **m3**: `didUpdateWidget` now also calls `_scheduleScrollToActive()` when `!identical(widget.lines, oldWidget.lines)` (true exactly when the Cubit replaces the list, i.e. `generating -> ready`; false for `activeIndex`-only emissions, where `lines` keeps its reference per `LessonCubit.copyWith`), so a line that grows when translations arrive gets re-scrolled into view instead of staying put until the next index change.
- `lib/features/lesson/presentation/widgets/lesson_line_tile.dart` — **m1**: inactive hanzi opacity raised from `alpha: 0.6` to `alpha: 0.8` (light theme ~3.8:1, meets the 3:1 large-text minimum; dark theme stays comfortably above it). **m5**: replaced the 4 dp all-around `BorderSide` on the `Card`'s `RoundedRectangleBorder` with a 4 dp leading `Container(color: primary)` in an `IntrinsicHeight`/`Row` (`Expanded` content beside it), `Card.clipBehavior: Clip.antiAlias` added so the bar respects the rounded corner. `primaryContainer` tint, elevation bump and the "Current line" `Semantics` label are unchanged, so NFR7 ("more than color") still holds.
- `docs/tasks/TASK-004/plan.md` — annotated items #5 and #6 with the round-1 fixes applied.

**Verification for M1 (not committed, scratch-only, same method code-reviewer used):** pumped the real `LessonView` with a `MockCubit<LessonState>` (via `bloc_test`) at 800×360, 360×640 and 360×800, at text scale 1.0 and 2.0, in the `vi` locale, for `transcribing`, `transcriptionFailure` (`NetworkFailure`), `noSpeech` and `lessonFailure` (one-line script + `NetworkFailure`) — the exact matrix from `review.md` M1 plus `lessonFailure`. All 24 combinations rendered with zero `FlutterError` overflow exceptions (checked via `FlutterError.onError`). The scratch test file was deleted before this handoff entry; it is not part of the repo.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues found · `flutter test` ✅ 102 passed, 0 failed (same count as before this fix pass; no test files added or changed, per task instruction).

**Notes for code-reviewer (round 2):** M1's fix matches the reviewer's suggested shape exactly (the `_ScrollableFill` helper and moving `_TopSlot` into the scroll view), so the 800×360/360×640/2.0x cases listed in review.md should now be clear — re-check landscape and 2.0x if you want independent confirmation. The "optional" landscape video-cap reduction (M1 fix suggestion #3) was **not** applied — the scroll fix alone already removes the overflow in the probe above, so it was judged unnecessary; flag if you'd still like it for layout aesthetics rather than overflow. m2 (per-tile rebuild isolation), m4 (file length / `_buildPhaseArea` extraction) and m6 (no unit/bloc tests) are unchanged from round 1 and remain open by design (caller's instruction: fix M1 + m1/m3/m5 only, leave m2/m4/m6 as accepted trade-offs). Note `lesson_page.dart` and `lesson_script_view.dart` are still over the ~150-line guideline (m4, deferred) — `_ScrollableFill` added a few lines to the former.
**Blockers / questions:** none.

## 7. code-reviewer — 2026-12-05 (review round 2)
**Status:** DONE (review round 2). Verdict: **APPROVE WITH COMMENTS**
**Plan items:** none owned (review step)
**Files changed:**
- docs/tasks/TASK-004/review.md (overwritten, Round: 2)

**Contracts for the next agent:** none changed.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues · `flutter test` ✅ 102 passed, 0 failed · independent scratch layout probe (not committed): 48/48 (6 phases × 800×360, 640×320, 360×640, 360×800 × 1.0x/2.0x) with no overflow · m3 probe: the active line is re-scrolled into view after generating → ready.

**Round-1 fixes verified:** M1 ✅ · m1 ✅ · m3 ✅ · m5 ✅. m2, m4 and m6 (plus n1, n2) are still open by caller decision; put them in the follow-up ticket.

**BLOCKER / MAJOR:** none.

**New MINOR / NIT:**
- 🟡 m7: AC25 "active line fully visible" cannot hold at 2.0x in landscape or on short portrait screens. This is a conflict between FR3 (40% cap, stacked layout) and AC25. Owner: **task-analyst** (record a deviation or schedule a landscape side-by-side layout) → ui-developer (optional cheap fix: `alignment: 0` when the tile is taller than the viewport).
- 🟡 m8: the lesson-failure banner and the generating strip scroll out of view during playback, so "Try again" is hard to find. Owner: **ui-developer** (pin `_TopSlot` with a bounded max height), or accept it.
- ⚪ n3: the leading bar is added only when active, which causes a 4 dp reflow; `IntrinsicHeight` runs on every tile.

**Notes for pr-creator:** OK to proceed. Plan item 8 (manual pass: Q2 Groq mov/m4v, Android `.webm` picker, device check) is still required before merge. List m7 and m8 in the PR description as known follow-ups if they are not fixed first.
**Blockers / questions:** m7 needs a product decision. It does not block the merge.

## 8. ui-developer — 2026-12-05 (review round 2 fix pass, m8 only)
**Status:** DONE
**Plan items:** #6 (fix pass against `review.md` round 2, finding m8 only; m7 left untouched per caller instruction — it is accepted as a known limitation)
**Files changed:**
- `lib/features/lesson/presentation/widgets/lesson_script_view.dart` — **m8**: `build()` now wraps the whole view in a `LayoutBuilder` → `Column` with two children instead of one `SingleChildScrollView`: (1) `ConstrainedBox(maxHeight: constraints.maxHeight * 0.5)` (falls back to `double.infinity` only if the incoming height is itself unbounded, which does not happen in this screen's layout) wrapping a `SingleChildScrollView` around `_TopSlot` (the generating strip / `LessonFailureBanner`); (2) `Expanded(child: SingleChildScrollView(...))` with the lines `Column` and the vocabulary section, unchanged from round 1's M1 fix. The top slot is no longer a child of the lines' scroll view, so `Scrollable.ensureVisible` on the active line (still unchanged, `didUpdateWidget`/m3 logic untouched) can never carry the banner off screen with it — the top slot has its own, independent scroll region, capped so it can never itself overflow. Updated the class doc comment and the `build()` comment to describe the new shape and why (cites review round 2, m8).
- `docs/tasks/TASK-004/plan.md` — item #6 annotated with the m8 fix; m7 called out explicitly as the accepted spec-conflict limitation, left untouched.

**Verification (scratch-only, not committed, deleted before this handoff entry):** pumped the real `LessonView` with a `MockCubit<LessonState>` (`bloc_test`) in the `vi` locale (matching the round-2 reviewer's own probe) for `lessonFailure` with 20 lines and `activeIndex: 15` (an active line deep into a long script, the exact mechanism m8 described) at 800×360, 640×320 and 360×640, at text scale 1.0 and 2.0 (6 of 6 combinations): the "Thử lại" (Try again) button is directly visible, with no manual scrolling, in every combination except one. The one exception — 360 dp wide @ 2.0x — is **not** a regression from this fix: I isolated it and confirmed the *same* 360×640-@2.0x case already produced an abnormally tall `LessonFailureBanner` (~920 dp, from a `Card`/`Row` height of 920 vs. the lines' own line-tile cards at ~440 dp) under the **pre-fix** code too (reconstructed and re-tested locally, not committed). Root cause: `LessonFailureBanner`'s `Row` (icon, `Expanded(Text)`, `TextButton`) does not wrap the `TextButton` in anything flexible, so at narrow widths + 2.0x text scale the fixed-size button and icon alone can approach or exceed the available width, squeezing the `Expanded` message text into a column only a few dp wide and forcing it to wrap into dozens of lines — independent of scrolling/pinning. This is a **separate, pre-existing bug in `lesson_failure_banner.dart`**, not introduced or fixed by this pass, and in the same family as m7 (both are "2.0x text scale + narrow/landscape viewport" layout limits) — I did not fix it, per the instruction to leave m7 (and, by the same reasoning, this sibling issue) untouched and out of scope for this pass. With this fix, the banner is at least independently scrollable to reach "Try again" in that one extreme case (verified: dragging the top slot's own `Scrollable` by 2000 logical px brings the button into bounds), instead of being carried away by the *lines'* auto-scroll with no way back, which was m8's actual complaint. Also re-checked the m3 regression (generating with 20 hanzi-only lines, `activeIndex: 9` → `ready` with the same 20 lines aligned): the active line is still found within the viewport after `pumpAndSettle`, so moving the top slot out of the lines' scroll view did not break `Scrollable.ensureVisible` finding the correct (nearest) `Scrollable` ancestor for the active tile.

**New finding for code-reviewer / task-analyst (not fixed, flagging only):** `LessonFailureBanner`'s `Row` (icon + message + "Try again") has no flex/wrap protection around the `TextButton`; at 360 dp width and 2.0x text scale this makes the banner's own height balloon to roughly 900+ dp (and, in English — "Try again" is wider than Vietnamese's "Thử lại" — it also throws an actual `RenderFlex` horizontal-overflow assertion, reproduced in isolation with just `LessonFailureBanner` in a plain `Scaffold`, no `LessonScriptView`/`LessonPage` involved). This is independent of m7/m8 and was not caught by either round's "zero overflow" probes because those used the `vi` locale (shorter button label, narrows but does not close the margin) and did not inspect the banner's own rendered height. Suggested owner: ui-developer, likely fix: put the message and the button in a `Column` (message row above, `Align(alignment: Alignment.centerRight, child: TextButton(...))` below) instead of one `Row`, or wrap the `TextButton` in `Flexible` with `TextOverflow.ellipsis`/`maxLines` on its label.

**Checks:** `dart format --set-exit-if-changed lib test` ✅ (0 changed) · `flutter analyze` ✅ No issues found · `flutter test` ✅ 102 passed, 0 failed (same count; no test files added or changed, per task instruction — no TEST item for this task, spec NFR9).

**Notes for code-reviewer (round 3, if run):** m8's described mechanism (top slot scrolling away with the lines) is fixed and verified exactly as review.md round 2 suggested (ConstrainedBox + SingleChildScrollView, capped at half the available height). The newly-found `LessonFailureBanner` Row-sizing issue (previous paragraph) is a new, separate finding — recommend filing it alongside m7 in the follow-up ticket, or as a new MINOR in a round-3 review. m2, m4, m6 and the NITs (n1, n2, n3) are unchanged and still open by caller decision, per round 2.
**Blockers / questions:** none. m7 was explicitly left untouched per the caller's instruction. The new `LessonFailureBanner` Row-sizing issue is flagged, not fixed, and does not block this pass.
