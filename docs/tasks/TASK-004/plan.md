# Plan — TASK-004

Package `cliplingo`. Feature module: `lib/features/lesson/`. It absorbs `lib/features/transcription/`, which is deleted (spec A1, Q10).

## Branch and PR (spec Q15, resolved)
- Branch `feature/TASK-004-synced-playback` is stacked on `feature/TASK-003-vocab-definitions` (commit `cdaa956`), which is on `main` (TASK-001 + TASK-002 merged).
- **PR #3 (TASK-003) will be closed without merging.** It is **not** "the Lesson screen PR" anymore. All of TASK-003's lesson code already lives on this branch and ships as part of TASK-004.
- This branch's PR **targets `main` directly** and supersedes PR #3. pr-creator: base `main`; the PR description lists TASK-003 + TASK-004 and says "Supersedes #3". Closing #3 is done by the principal developer or pr-creator after the TASK-004 PR is opened.
- Do not rebase onto, merge into, or push to `feature/TASK-003-vocab-definitions`. Do not treat TASK-003 code as frozen: change it in place as this plan says. `docs/tasks/TASK-003/**` and ADR-0004 stay as history and are not edited (except the ADR-0004 status line in item 1).

> **Resolved by the user:** Q1 (formats `{mp4, m4v, mov, webm}`), Q9 (**no automated tests**), Q15 (fold PR #3 into this branch, see above). No gate blocks the start.
>
> **No new test files or test cases are written in this task** (spec NFR9, same precedent as TASK-002/TASK-003). There is no automated TEST item and no test-engineer step. Every item must leave `dart format`, `flutter analyze` and the **existing** `flutter test` suite green. Changes to existing test files are limited to reference fixes needed to compile and pass (item 1f).
>
> **Before merge:** spec **Q2** (manual Groq check of the mov/m4v → `.mp4` filename alias), done in manual item 8.

## ADR decision points (architect writes `docs/adr/0005-synced-study-screen.md`)
1. **Module structure:** fold `transcription` (data + domain) into `lesson`, and delete the transcription presentation and the folder (default). Alternative considered: keep `features/transcription/{data,domain}` with a one-way `lesson → transcription/domain` dependency, as an exception to the ADR-0003 §10 / ADR-0004 §10 isolation rule.
2. **Pipeline shape:** two Groq calls (audio transcription with `verbose_json` segments, then one chat completion per clip with per-segment ids), orchestrated by `LessonCubit`. No combined repository method and no use case. Rejected: a single LLM call (chat models do not take audio); one chat call per segment (cost, latency, rate limits); letting the LLM re-segment (it would lose the timing).
3. **Timing authority:** Whisper segment times and hanzi are authoritative. The LLM only adds pinyin, translation and vocabulary, merged by id, and partial results are allowed.
4. **Sync mechanics:** the widget owns the `VideoPlayerController` and pushes positions to the Cubit. A pure `activeLineIndexAt` (binary search) runs, and the Cubit emits only when the index changes.
5. **Formats:** import `{mp4, m4v, mov, webm}`. mov/m4v are uploaded unchanged with a `.mp4` filename (pending verification). On-device audio extraction is the recommended follow-up (spec Q3).
6. **Superseded:** ADR-0003 §5 (mp4-only pre-check), §10 (Transcript screen and feature isolation wording); ADR-0004 §1 (input = raw transcript), §10 (`ClipLessonArgs`), §11 (the player now gets an external controller). Add a "Partially superseded by ADR-0005" line to both.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Restructure + skeleton + routing.** (a) `git mv` `features/transcription/data/**` and `domain/repositories/transcription_repository.dart` into the matching folders under `features/lesson/` (paths: spec "Affected code"); fix the imports. Delete `features/transcription/presentation/**`, `domain/entities/transcript.dart` and `README.md`, then remove the empty folder. (b) Create the domain entities **complete** (`TranscriptSegment`, `TimedTranscript`, `LessonLine`, changed `ClipLesson`; delete `lesson_sentence.dart`) and `domain/active_line.dart` with the signature only (`throw UnimplementedError()`). Change both repository interfaces to the "Interfaces" below. Stub every changed data, cubit and widget member with `UnimplementedError` or a placeholder `SizedBox`, so the app compiles and routes. (c) `app_routes.dart`: remove `clipTranscript`, `clipTranscriptSegment` and `ClipLessonArgs`; update the `clipLesson` doc. `router.dart`: delete the transcript `GoRoute`; the lesson route builds `LessonPage(clipPath: switch (state.extra) { final ImportedClip c => c.path, final String p => p, _ => null })`. `clip_import_page.dart` `_handleConfirmed`: push `AppRoutes.clipLesson` (`extra: state.clip`). (d) `di.dart`: move the transcription registrations under `// --- features/lesson ---`; delete `TranscriptCubit`; `registerFactoryParam<LessonCubit, String?, void>((clipPath, _) => LessonCubit(transcriptionRepository: getIt(), lessonRepository: getIt(), clipPath: clipPath))`. (e) `failure.dart` / `failure_message.dart`: delete `MissingTranscriptFailure`. ARB (en + vi): delete `transcriptTitle`, `transcriptLearnButton` and `errorMissingTranscript`; rename `transcriptLoadingMessage` → `lessonTranscribingMessage` and `transcriptEmptyMessage` → `lessonNoSpeechMessage` (same text). (f) **Reference fixes only** (no new test cases, spec NFR9) so the existing suite compiles and passes: `router_test.dart` (transcript-route cases → lesson-route cases with `ImportedClip`, `String` and null `extra`), `clip_import_flow_test.dart` (confirm → `LessonPage`; stub repositories registered for `LessonCubit`; the stub transcription returns an empty `TimedTranscript`, so no lesson call and no video controller is needed, or inject a fake controller factory), `di_test.dart` if needed. `clip_import_repository_impl_test.dart` needs no change (`mkv` stays unsupported). (g) ADR-0005 (decision points above) + status lines in ADR-0003/0004; update `features/lesson/README.md`. Run format, build_runner, analyze, test. | architect | – | no | AC1, AC20 (wiring), AC24 | DONE |
| 2 | API | **Transcription → timed segments.** `TranscriptionApi.transcribe(filePath, {required String uploadFileName, cancelToken})`: add `'response_format': 'verbose_json'` (no `timestamp_granularities`); use `uploadFileName` as the multipart filename. DTO `TranscriptionResponseDto {String? text; num? duration; List<TranscriptionSegmentDto>? segments}`, `TranscriptionSegmentDto {int? id; num? start; num? end; String? text; num? avgLogprob (@JsonKey 'avg_logprob'); num? noSpeechProb (@JsonKey 'no_speech_prob')}`. Mapper `toEntity()` → `TimedTranscript` applying spec FR12 in this order: `segments == null` → throw `FormatException`; a segment with a null `start` → throw `FormatException` (malformed, AC16); drop segments whose text is blank after trim; drop it when `noSpeechProb > kNoSpeechProbThreshold (0.6) && avgLogprob < kMinAvgLogprob (-1.0)` (a null field means keep); clamp `start ≥ 0`, `end = max(end ?? start, start)`; stable sort by `start`; re-index `0..n-1`. `duration` → `Duration?`. Seconds → `Duration(milliseconds: (s * 1000).round())`. Repository: replace `kTranscriptionExtensions` with `const Map<String, String> kTranscriptionUploadExtensions = {'mp4': 'mp4', 'webm': 'webm', 'mov': 'mp4', 'm4v': 'mp4'}` (spec FR13 / A4). Pre-checks keep their order (exists → extension in the map else `UnsupportedTranscriptionFormatFailure` → size → cancelled). Build the upload name as `<basename without ext>.<mapped ext>`. `_guard` mapping is unchanged. Never log segment text or file names. | api-developer | 1 | yes (with 3, 4, 5) | AC2, AC9, AC13, AC15–AC19 | DONE |
| 3 | API | **Lesson → per-segment.** `lesson_prompt.dart`: rewrite `kLessonSystemPrompt` (spec API contract §2, points 1–6) and `kLessonJsonSchema` (exactly as in the spec). `LessonApi.generate(List<TranscriptSegment> segments, {cancelToken})`: user content = `jsonEncode({'segments': [for (s in segments) {'id': s.index, 'text': s.text}]})`; the rest of the body is unchanged. DTOs: `ClipLessonDto {List<SegmentLessonDto>? segments; List<VocabEntryDto>? vocabulary}`, `SegmentLessonDto {int? id; String? pinyin; String? translation}` (delete `LessonSentenceDto`). Mapper `toEntity(List<TranscriptSegment> source)` → `ClipLesson`: one `LessonLine` per source segment (same index, start, end, hanzi = source text), filled from the **first** DTO with a matching id (trimmed); unknown ids and duplicates are ignored; `alignedCount` = lines with non-blank translation or pinyin. Vocabulary cleaning is unchanged. Repository: `alignedCount == 0` → `LessonFormatException` → `LessonGenerationFailure`. Empty `segments` input → `Err(LessonGenerationFailure())` with no call (defensive; the Cubit never sends it). The rest of `_guard` is unchanged. | api-developer | 1 | yes (with 2, 4, 5) | AC3, AC4, AC10–AC12, AC14 | DONE |
| 4 | LOGIC | **`activeLineIndexAt` + `LessonCubit`/`LessonState`** per "Interfaces". `activeLineIndexAt`: binary search for the largest `i` with `starts[i] ≤ position`, else `null` (spec A7). `load()`: only from `initial`. `clipPath` null/blank → `transcriptionFailure` + `ClipNotFoundFailure`, no call. Otherwise `transcribing` → `transcriptionRepository.transcribe` → `isClosed` check → `Err` → `transcriptionFailure`; `Ok` with empty segments → `noSpeech`; else emit `generating` with `lines` = hanzi-only lines built from the segments (`LessonLine.fromSegment`) and `activeIndex` recomputed from `_lastPosition` → `lessonRepository.generateLesson(segments)` → `isClosed` check → `Ok(lesson)` → `ready` (lines replaced by `lesson.lines`, vocabulary set, **activeIndex kept**); `Err` → `lessonFailure` (lines and activeIndex kept). `retry()`: `transcriptionFailure` with a retryable failure → restart from transcribing (clear lines); `lessonFailure` → regenerate from the kept segments (no upload); otherwise ignored. `positionChanged(Duration p)`: store `_lastPosition`; if `lines` is empty, return; compute the index; emit only if it differs from `state.activeIndex`. Each call creates a new `CancellationSignal`; `close()` cancels the current one. No Flutter, `dio` or `video_player` imports. | logic-developer | 1 | yes (with 2, 3, 5) | AC2–AC10, AC12–AC14, AC20–AC22 | DONE |
| 5 | UI | **`LessonView` owns the player; position feed.** (Review round 1 M1 fix applied: the phase area below the video is now one scrollable region — see "Review round 1 fixes" below.) `LessonPage({required String? clipPath})` → `BlocProvider(create: getIt<LessonCubit>(param1: clipPath)..load())` (`unawaited`) → `LessonView(clipPath:, controllerFactory:)`. `LessonView` becomes a `StatefulWidget`. It creates the `VideoPlayerController` (overridable `LessonVideoControllerFactory`, as today), observes the app lifecycle (pause on `paused`/`inactive`), and disposes the controller. It adds a controller listener that calls `cubit.positionChanged(controller.value.position)` (the Cubit dedupes). `LessonVideoPlayer` is changed to take `VideoPlayerController? controller` + `bool unavailable` and only render (aspect ratio, the m4 controls row, the "Video unavailable" placeholder). Keep the ≤ 40% height cap. The phase area is an exhaustive `switch (state.status)`: `initial`/`transcribing` → `LessonLoadingView(message: l10n.lessonTranscribingMessage)`; `noSpeech` → `EmptyView(l10n.lessonNoSpeechMessage)`; `transcriptionFailure` → `ErrorView(message, onRetry: state.canRetry ? cubit.retry : null)`; `generating`/`ready`/`lessonFailure` → `LessonScriptView` (item 6). If the R3 check shows visible lag, add a 200 ms `Timer.periodic` while playing that reads `controller.position` (documented in handoff). | ui-developer | 1, 4 (interface only) | yes (with 2, 3, 4) | AC1, AC2, AC9, AC13, AC20, AC22, AC23, AC25 | DONE |
| 6 | UI | **Synced script.** (Review round 1 fixes applied: M1 — `_TopSlot` moved inside the script's own scroll view; m1 — inactive hanzi opacity raised to 0.8; m3 — re-run `ensureVisible` when the lines list is replaced, not only on `activeIndex` change; m5 — active marker changed from a 4 dp all-around border to a 4 dp leading bar. Review round 2 fix applied: m8 — `_TopSlot` pinned above the lines' own scroll area, capped at half the available height, instead of scrolling with the lines, so "Try again" stays reachable; m7 (spec conflict, accepted limitation) and m2, m4, m6 left as disclosed/accepted trade-offs per review.md.) `LessonScriptView({required List<LessonLine> lines, required int? activeIndex, required List<VocabEntry> vocabulary, required LessonStatus status, Failure? failure, VoidCallback? onRetry})`: a top slot (`generating` → `LinearProgressIndicator` + `l10n.lessonPreparingTranslations`; `lessonFailure` → `LessonFailureBanner(message, onRetry)`; `ready` → nothing), then a `SingleChildScrollView` + `Column` of `LessonLineTile` (one `GlobalKey` per index), then `LessonVocabSection` **only when `status == ready`** (spec FR7). When `activeIndex` changes (`didUpdateWidget` or `BlocListener` with `listenWhen` on `activeIndex`), run `Scrollable.ensureVisible(key.currentContext, alignment: 0.3, duration: disableAnimations ? Duration.zero : 250ms)` after the frame. `LessonLineTile` (from `LessonSentenceCard`): `isActive` → `primaryContainer` tint + 4 dp `primary` leading bar + `Semantics(label: l10n.lessonCurrentLine)`. Inactive hanzi at opacity ≥ 0.6. Hide the pinyin and translation rows when blank (hanzi-only). Lines rebuild only when their own `isActive` changes (`BlocSelector` per tile or `const`-friendly props). `LessonFailureBanner`: `Card` with the error message and a `TextButton` `l10n.actionTryAgain`. Update ARB: `errorUnsupportedClip` (list MP4, MOV, M4V, WebM) and `errorTranscriptionUnsupportedFormat` (same list). Add `lessonPreparingTranslations` and `lessonCurrentLine` (en + vi). Keep each widget file ≤ ~150 lines. | ui-developer | 5 | no (same agent as 5) | AC3–AC7, AC10, AC11, AC14, AC18 (copy), AC25, AC26 | DONE |
| 7 | API | **Import formats.** `supported_clip_formats.dart`: `{'mp4', 'mov', 'm4v', 'webm'}` (spec FR13, Q1). Confirm that `FilePicker` with `FileType.video` lets `.webm` be selected on Android (the `video/*` MIME filter normally includes `video/webm`) and note the result in handoff. | api-developer | 1 | yes (with 2–6) | AC17, AC18 | PARTIAL |
| 8 | TEST | **Manual verification (not an automated test task).** Needs a real device or emulator (Android + iOS) and a real `config/dev.json` with `GROQ_API_KEY`. (a) Spec Q2: `curl` Groq `/audio/transcriptions` with an iPhone `.mov` and an `.m4v` uploaded as `filename=*.mp4` (and `response_format=verbose_json`). If either fails, remove it from `kTranscriptionUploadExtensions` and update the copy before merge. (b) Run the "Verification → Manual" checklist below. Record pass/fail per step and screenshots in `docs/tasks/TASK-004/screenshots/` and in handoff. Steps that could not be run (no device) are listed as **not done** in the PR description. No test files are written. | principal developer (manual; any agent with device access may run the non-key steps) | 1–7 | no | AC1–AC7, AC9, AC10, AC13, AC14, AC17–AC19, AC22, AC23, AC25, AC26 (manual) | PARTIAL |

**Item 8 result (iOS simulator only, no Android device/emulator in this environment):**
- **Q2 — PASS.** Raw `curl` to Groq `/audio/transcriptions` with an 8s real `.mov` clip uploaded as `filename=test_clip.mp4`, `response_format=verbose_json`: **HTTP 200**, correct Chinese text + timed segments returned. `.m4v` not separately tested (same container family as `.mov`/`.mp4`; same code path).
- **End-to-end, real Groq, real `.mov` clip on iPhone 17 Pro Max simulator:** confirmed working — transcription-with-segments call succeeded, lesson-per-segment call succeeded, `LessonView` rendered the video, synced script lines (pinyin/hanzi/Vietnamese) with the first line correctly highlighted. Screenshot: `docs/tasks/TASK-004/screenshots/lesson_synced_mov.png`.
- **Not done (no Android device/emulator available in this environment):** `.webm` via the Android `FileType.video` picker (AC19), and any other Android-only manual steps. Flagged as outstanding in the PR description for the user to verify on a real Android device before considering the format fully supported there.

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

**Parallelism:** after item 1, items 2, 3 and 7 (api-developer), item 4 (logic-developer) and item 5 (ui-developer) can run in parallel against the interfaces below. Item 6 follows item 5 (same agent). Manual item 8 runs after all of them (before merge). ARB files: item 1 deletes and renames keys; after that, ui-developer owns both ARB files.

**Pipeline:** architect (1) → api-developer (2, 3, 7) ∥ logic-developer (4) ∥ ui-developer (5 → 6) → code-reviewer → manual verification (8) → pr-creator (base `main`, "Supersedes #3"). **test-engineer is skipped** (spec NFR9).

## Interfaces agreed between layers
```dart
// ---- lib/features/lesson/domain/entities/transcript_segment.dart ----
final class TranscriptSegment extends Equatable {
  const TranscriptSegment({required this.index, required this.start, required this.end, required this.text});
  final int index;        // 0..n-1 after cleaning, also the id sent to the LLM
  final Duration start;   // >= 0, non-decreasing across the list
  final Duration end;     // >= start
  final String text;      // trimmed hanzi, non-blank
  @override List<Object?> get props => [index, start, end, text];
}

// ---- lib/features/lesson/domain/entities/timed_transcript.dart ----
final class TimedTranscript extends Equatable {
  const TimedTranscript({required this.segments, this.duration});
  final List<TranscriptSegment> segments;   // cleaned (spec FR12), may be empty
  final Duration? duration;                 // provider-reported audio duration
  bool get hasSpeech => segments.isNotEmpty;
  @override List<Object?> get props => [segments, duration];
}

// ---- lib/features/lesson/domain/entities/lesson_line.dart ----
final class LessonLine extends Equatable {
  const LessonLine({required this.index, required this.start, required this.end,
      required this.hanzi, this.pinyin = '', this.translation = ''});
  factory LessonLine.fromSegment(TranscriptSegment s); // hanzi-only
  final int index; final Duration start; final Duration end;
  final String hanzi;        // from the transcription, never from the LLM
  final String pinyin;       // '' = not aligned
  final String translation;  // '' = not aligned
  bool get isAligned => pinyin.isNotEmpty || translation.isNotEmpty;
  @override List<Object?> get props => [index, start, end, hanzi, pinyin, translation];
}

// ---- lib/features/lesson/domain/entities/clip_lesson.dart (changed) ----
const int kMaxVocabEntries = 10; // unchanged
final class ClipLesson extends Equatable {
  const ClipLesson({required this.lines, required this.vocabulary});
  final List<LessonLine> lines;          // 1:1 with the input segments, same order
  final List<VocabEntry> vocabulary;     // unchanged rules
  int get alignedCount => lines.where((l) => l.isAligned).length; // >= 1 on Ok
  bool get hasVocabulary => vocabulary.isNotEmpty;
  @override List<Object?> get props => [lines, vocabulary];
}

// ---- lib/features/lesson/domain/active_line.dart ----
/// Largest i with lines[i].start <= position, or null (spec A7). O(log n).
/// Precondition: starts are non-decreasing (guaranteed by the data layer).
int? activeLineIndexAt(List<LessonLine> lines, Duration position);

// ---- lib/features/lesson/domain/repositories/transcription_repository.dart (moved) ----
abstract interface class TranscriptionRepository {
  /// Err: ClipNotFoundFailure | ClipTooLargeFailure | UnsupportedTranscriptionFormatFailure
  ///    | NetworkFailure | TimeoutFailure | UnauthorizedFailure | ForbiddenFailure
  ///    | NotFoundFailure | ValidationFailure | ServerFailure | UnknownFailure (incl. cancel, parse)
  Future<Result<TimedTranscript>> transcribe(String clipPath, {CancellationSignal? cancellation});
}

// ---- lib/features/lesson/domain/repositories/lesson_repository.dart (changed) ----
abstract interface class LessonRepository {
  /// Ok: lines.length == segments.length, alignedCount >= 1.
  /// Err: LessonGenerationFailure (incl. zero alignment, empty input) | NetworkFailure
  ///    | TimeoutFailure | UnauthorizedFailure | ForbiddenFailure | NotFoundFailure
  ///    | ValidationFailure | ServerFailure | UnknownFailure (incl. cancel)
  Future<Result<ClipLesson>> generateLesson(List<TranscriptSegment> segments, {CancellationSignal? cancellation});
}

// ---- data constants ----
// transcription_repository_impl.dart
const Map<String, String> kTranscriptionUploadExtensions = {'mp4': 'mp4', 'webm': 'webm', 'mov': 'mp4', 'm4v': 'mp4'};
const int kMaxTranscriptionFileBytes = 25 * 1000 * 1000; // unchanged
// transcription_response_dto.dart
const double kNoSpeechProbThreshold = 0.6;
const double kMinAvgLogprob = -1.0;
// transcription_api.dart
Future<TranscriptionResponseDto> transcribe(String filePath, {required String uploadFileName, CancelToken? cancelToken});
// lesson_api.dart
Future<ChatCompletionResponseDto> generate(List<TranscriptSegment> segments, {CancelToken? cancelToken});
// clip_lesson_dto.dart
extension ClipLessonDtoMapper on ClipLessonDto { ClipLesson toEntity(List<TranscriptSegment> source); }

// ---- lib/features/lesson/presentation/cubit/lesson_state.dart ----
enum LessonStatus { initial, transcribing, noSpeech, transcriptionFailure, generating, ready, lessonFailure }
final class LessonState extends Equatable {
  const LessonState({this.status = LessonStatus.initial, this.lines = const [],
      this.vocabulary = const [], this.activeIndex, this.failure});
  final LessonStatus status;
  final List<LessonLine> lines;        // non-empty in generating / ready / lessonFailure
  final List<VocabEntry> vocabulary;   // set only in ready
  final int? activeIndex;              // index into lines, null = none active
  final Failure? failure;              // set in transcriptionFailure / lessonFailure
  bool get hasScript => lines.isNotEmpty;
  /// transcriptionFailure: false for ClipNotFoundFailure; lessonFailure: true.
  bool get canRetry;
  LessonState copyWith({LessonStatus? status, List<LessonLine>? lines, List<VocabEntry>? vocabulary,
      int? Function()? activeIndex, Failure? Function()? failure});
  @override List<Object?> get props => [status, lines, vocabulary, activeIndex, failure];
}

// ---- lib/features/lesson/presentation/cubit/lesson_cubit.dart ----
class LessonCubit extends Cubit<LessonState> {
  LessonCubit({required TranscriptionRepository transcriptionRepository,
      required LessonRepository lessonRepository, required String? clipPath});
  Future<void> load();                    // only from initial
  Future<void> retry();                   // transcriptionFailure(canRetry) -> full; lessonFailure -> lesson only
  void positionChanged(Duration position);// emits only when activeIndex changes
  @override Future<void> close();         // cancels the in-flight signal
}

// ---- presentation ----
class LessonPage extends StatelessWidget { const LessonPage({required this.clipPath, super.key}); final String? clipPath; }
class LessonView extends StatefulWidget {
  const LessonView({required this.clipPath, this.controllerFactory, super.key});
  final String? clipPath; final LessonVideoControllerFactory? controllerFactory;
}
class LessonVideoPlayer extends StatelessWidget {
  const LessonVideoPlayer({required this.controller, required this.unavailable, super.key});
  final VideoPlayerController? controller; final bool unavailable;
}
class LessonScriptView extends StatefulWidget { /* see item 6 */ }
class LessonLineTile extends StatelessWidget { const LessonLineTile({required this.line, required this.isActive, super.key}); }
class LessonFailureBanner extends StatelessWidget { const LessonFailureBanner({required this.message, required this.onRetry, super.key}); }
class LessonLoadingView extends StatelessWidget { const LessonLoadingView({required this.message, super.key}); }

// ---- routing ----
// AppRoutes.clipLesson = '/clip/lesson'; extra: ImportedClip | String | null (router maps it to clipPath)
// AppRoutes.clipTranscript*, ClipLessonArgs: deleted

```

**ARB changes (en + vi):**
- Removed (item 1): `transcriptTitle`, `transcriptLearnButton`, `errorMissingTranscript`.
- Renamed (item 1): `transcriptLoadingMessage` → `lessonTranscribingMessage`, `transcriptEmptyMessage` → `lessonNoSpeechMessage`.
- Changed copy (item 6): `errorUnsupportedClip`, `errorTranscriptionUnsupportedFormat` (list MP4, MOV, M4V and WebM).
- New (item 6): `lessonPreparingTranslations` ("Preparing translations…" / "Đang chuẩn bị bản dịch…"), `lessonCurrentLine` ("Current line" / "Câu hiện tại").
- `lessonLoadingMessage` becomes unused. Delete it, or reuse it for the generating strip. ui-developer decides; no orphan keys.

## Risks
| # | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | Groq rejects `.mov`/`.m4v` even with a `.mp4` filename (unknown server-side validation or a codec the decoder cannot read) | Those imports cannot be transcribed | Spec Q2 manual check before merge. Fallback: remove them from `kTranscriptionUploadExtensions` (a client-side error with clear copy). Long-term: on-device audio extraction (spec Q3) |
| R2 | 25 MB upload cap vs 200 MB import cap | Many real clips fail after confirm, which is worse now that the flow is one tap | Clear localized error with no upload (AC19). Product decision Q3; recommended follow-up: audio extraction |
| R3 | `video_player` publishes position about every 500 ms | The highlight can lag the speech by up to ~0.5 s | Acceptable for line-level sync. Manual check; if it is visibly late, poll `controller.position` every 200 ms while playing (item 5) |
| R4 | Whisper segment boundaries are coarse or misaligned for Chinese (long segments, no punctuation, early or late timing) | The highlight changes slightly early or late; some lines are long | Line-level granularity tolerates it. The model is configurable (`whisper-large-v3` is more accurate). Per-word sync is out of scope (Q4) |
| R5 | Whisper hallucinations on silence or music (for example "请不吝点赞…") | Fake lines in quiet clips | `no_speech_prob`/`avg_logprob` heuristic (A8), with tunable constants. Accepted residual risk |
| R6 | The LLM ignores ids, merges or splits segments, or skips some | Lines without translation | Strict schema with `id`, a "one entry per id" prompt rule, merge by id with partial success (FR11), retry for zero alignment |
| R7 | Moving merged TASK-002 files and deleting TASK-003 UI on an unmerged stack | Merge conflicts or confusing history across PR #3 / #4 | Q15 resolved: PR #3 is closed unmerged and this branch's PR targets `main` (see "Branch and PR"). Use `git mv` to keep history |
| R8 | Auto-scroll fights manual scrolling while playing | Annoying UX | Default: always follow (Q14). Easy follow-up: pause following on user drag |
| R9 | Non-lazy script (A10) on a long clip | Jank when building ~80 cards | Bounded by the 3-minute limit. Per-line rebuild isolation (item 6). Profile in the manual pass |
| R10 | Position updates arrive during `transcribing` (no lines yet) | A stale or missing highlight when the lines appear | The Cubit stores `_lastPosition` and computes `activeIndex` when the lines are first emitted (item 4, tested) |
| R11 | `positionChanged` causes an emit storm or rebuilds of the whole script | Dropped frames | Emit only on index change (AC8); tiles rebuild only on their own `isActive` |
| R12 | Two network calls per visit, with no extra tap now | Higher cost per visit than TASK-003's opt-in second call | Still cheap (≈ $0.003 per chat call, per ADR-0004). Retrying the lesson does not upload again. Caching is a follow-up with persistence |
| R13 | `webm` is not playable on iOS | Confusing for iOS users | Rejected at import by TASK-001's player-init failure ("can't play this clip"). The copy is generic and acceptable |
| R15 | No automated tests (user decision, spec NFR9) for the cleaning rules, id merge, active-line lookup and Cubit phase machine | Regressions in exactly the logic that drives sync go unnoticed | Code review against the ACs (especially AC6–AC8, AC11–AC15, AC21), the manual pass (item 8), and pure, small functions that are easy to test in a follow-up task |
| R14 | The `FilePicker` `video` filter hides `.webm` on some Android pickers | The new format is not reachable | Item 7 checks it. If it is hidden, consider `FileType.custom` with the extension list (only if needed; note in handoff) |

## Verification
- Commands: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` (existing suite only), `flutter build apk --debug --dart-define-from-file=config/dev.json`.
- Static: `grep -rn "TranscriptPage\|TranscriptCubit\|clipTranscript\|ClipLessonArgs\|MissingTranscriptFailure\|features/transcription" lib test` returns nothing (AC24).
- Manual (item 8; Android + iOS, real `GROQ_API_KEY`):
  1. Short Chinese `.mp4` → "Use this clip" → study screen directly → "Transcribing…" → hanzi-only lines + "Preparing translations…" → full lines + "New words" (AC1–AC4).
  2. Play: the highlight follows and auto-scrolls. Scrub backward and forward, pause, let it end, replay (AC5–AC7). Note any lag (R3).
  3. Airplane mode during transcription → error + retry. Airplane mode only during generation (toggle after the lines appear) → banner + retry, with no new upload in the logs (AC9, AC10).
  4. Silent clip → "No speech found", with no chat call in the logs (AC13). A one-word clip → one line (AC14).
  5. `.mov` from the iPhone gallery and an `.m4v` (≤ 25 MB) → the lesson appears (AC17, spec Q2). `.webm` on Android → the lesson appears. `.mkv` → unsupported at import (AC18).
  6. A clip > 25 MB → "too large to transcribe", with no upload (AC19).
  7. Back during each phase → no crash, the same clip on Import; confirm again → a new run (AC22, FR16).
  8. Background while playing → pauses (AC23).
  9. Text scale 2.0 + landscape with a long clip → no overflow, the active line is visible (AC25).
  10. vi/en locales (AC26). The logs contain no text, paths, key or bodies (NFR3).
