# Plan — TASK-003

Package: `cliplingo`. New feature module: `lib/features/lesson/`. Branch: `feature/TASK-003-vocab-definitions` (from `main` @ `05e0222`, which has TASK-001 and TASK-002).

> **No test files are written in this task** (user instruction). There is no TEST item and no test-engineer step. Every item must leave `flutter analyze` clean and the existing `flutter test` suite passing (spec A12).
>
> **Gates:** none. Spec **Q1** is resolved (Groq `openai/gpt-oss-120b`, existing `GROQ_API_KEY`), so item 2 is unblocked. Spec **Q3** is resolved: editing is a follow-up, so no item may add edit UI, editable state or persistence.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Lesson foundations and skeleton.** (a) `AppConfig`: add `lessonModel` (`String.fromEnvironment('LESSON_MODEL', defaultValue: defaultLessonModel)`, `static const defaultLessonModel = 'openai/gpt-oss-120b'`) as an **optional** named constructor parameter with that default, so `const AppConfig(baseUrl: '', flavor: 'test')` in the existing tests still compiles. Update the doc comments of `transcriptionBaseUrl`/`transcriptionApiKey` to say they are the Groq base URL and key shared by transcription and lesson generation. Add `"LESSON_MODEL": "openai/gpt-oss-120b"` to `config/dev.example.json`. (b) `core/error/failure.dart`: add `MissingTranscriptFailure` and `LessonGenerationFailure` under a new `// ---- Lesson ----` section. Add their cases to `failure_message.dart` and the ARB keys `errorMissingTranscript` and `errorLessonGeneration` (en + vi). (c) `app/app_routes.dart`: add `clipLesson`, `clipLessonSegment` and the `ClipLessonArgs` record typedef (no imports). (d) `app/router.dart`: add the sibling sub-route under `importClip` that builds `LessonPage` from `extra` (see Interfaces). (e) Feature skeleton: every file under "Interfaces" for `features/lesson/`, with signatures as listed and bodies `throw UnimplementedError()`. Entities, the `kMax*` constants and the state class are complete. `LessonPage`/`LessonView`/`LessonVideoPlayer` render a placeholder `SizedBox` so the route works. Add `lib/features/lesson/README.md`. (f) DI registrations in `app/di.dart`. (g) ADR `docs/adr/0004-lesson-generation-llm.md`: one combined chat-completion call, Groq `openai/gpt-oss-120b` reusing the existing Groq key (spec Q1, resolved by the user; list the rejected alternatives), editing deferred to a follow-up (spec Q3), strict JSON schema plus client-side cleaning, prompt-injection stance (transcript only in the `user` message, treated as data), shared dev-only key and the ADR-0003 proxy release blocker, timeouts and token cap, no cache and no auto-retry, feature isolation through `ClipLessonArgs`, the lesson's own video player (and the Q10 follow-up). Run `dart format`, `flutter analyze`, `flutter test`. | architect | – | no | AC6 (wiring), AC17 (wiring) | DONE |
| 2 | API | **Data layer (Groq chat completions).** Wire contract: spec "API contract" (Groq + `openai/gpt-oss-120b` confirmed, spec Q1; send `reasoning_effort: "low"`). `lesson_prompt.dart`: `kLessonSystemPrompt` (all six points in the spec) and `kLessonJsonSchema` (`Map<String, Object?>`, exactly as in the spec). `LessonApi.generate(transcript, {cancelToken})`: `POST '$baseUrl$kChatCompletionsPath'` (absolute URL) with JSON body per spec, `Options(headers: {'Authorization': 'Bearer $apiKey'}, sendTimeout: kLessonSendTimeout, receiveTimeout: kLessonReceiveTimeout)` and `cancelToken`. If the body is not a `Map<String, dynamic>`, throw `FormatException`. Return `ChatCompletionResponseDto`. DTOs: `@JsonSerializable(createToJson: false)`, all fields nullable, unknown fields ignored, `finish_reason` via `@JsonKey(name: 'finish_reason')`. In `LessonRepositoryImpl.generateLesson`: if the signal is already cancelled, return `Err(UnknownFailure())`. Otherwise bridge `whenCancelled` to `CancelToken.cancel()` and call the API in `_guard`. On 200, take `choices.firstOrNull`. If it is null, `finish_reason != 'stop'`, or `content` is null, throw `const LessonFormatException()` (private to the data layer, mapped to `LessonGenerationFailure`). `jsonDecode(content)`: a non-map or a decode error → `LessonFormatException`. Map with `ClipLessonDto.fromJson(...).toEntity()`, which applies FR10: trim everything, drop sentences with blank hanzi and vocab entries with blank word or meaning, dedupe by `word` (first wins), keep the first `kMaxVocabEntries`. If 0 sentences remain, throw `LessonFormatException`. `_guard`: `LessonFormatException`, `FormatException`, `TypeError` or `CheckedFromJsonException` → log `runtimeType` only → `LessonGenerationFailure`. `DioException` with status 400 and `error.code == 'json_validate_failed'` → `LessonGenerationFailure`. Any other `DioException` → `mapDioException(e)`. Anything else → log type → `UnknownFailure`. Never log the transcript, the content, the body or the key. Run build_runner, format and analyze. | api-developer | 1 | yes (with 3, 4, 5, 6) | AC2, AC7–AC15 | DONE (review round 1 M1 fixed: `_guard`'s `on Object` branch now maps `FormatException`/`TypeError`/`CheckedFromJsonException` to `LessonGenerationFailure`, everything else to `UnknownFailure`) |
| 3 | LOGIC | **`LessonCubit` + `LessonState`** per Interfaces. `generate()`: ignore the call while `loading` or after `success`. If the transcript is null or blank (`trim().isEmpty`), emit `failure` with `MissingTranscriptFailure` and **do not** call the repository. Otherwise emit `loading` (clear `failure`), create a new `CancellationSignal`, await `repository.generateLesson(transcript, cancellation: ...)`, then `if (isClosed) return;`. `Ok` → `success` + `lesson` (`failure: () => null`). `Err` → `failure` + `failure` (`lesson` stays null). `close()` cancels the active signal, then calls `super.close()`. Getters `canRetry` (`failure != null && failure is! MissingTranscriptFailure`) and `hasVocabulary`. The Cubit imports no Flutter and no `dio`. | logic-developer | 1 | yes (with 2, 4, 5, 6) | AC3, AC4, AC6–AC12, AC14, AC17 | DONE |
| 4 | UI | **Lesson screen (page, view and lesson area).** `LessonPage({required String? clipPath, required String? transcript})` → `BlocProvider(create: (_) { final c = getIt<LessonCubit>(param1: transcript); unawaited(c.generate()); return c; })` → `LessonView(clipPath: clipPath)`. `LessonView`: `Scaffold` + `AppBar(title: l10n.lessonTitle)` + `SafeArea` + `Column` with **(1)** `ConstrainedBox(maxHeight: MediaQuery.sizeOf(context).height * kLessonVideoMaxHeightFraction)` around `LessonVideoPlayer(clipPath: clipPath)`, and **(2)** `Expanded(BlocBuilder<LessonCubit, LessonState>)` with an exhaustive `switch (state.status)`: `initial`/`loading` → `LessonLoadingView` (spinner + `l10n.lessonLoadingMessage`). `success` → `LessonContentView(lesson: ...)`. `failure` → `ErrorView(message: failure.toMessage(l10n), onRetry: state.canRetry ? cubit.generate : null)`. `LessonContentView`: lazy `ListView` with one `LessonSentenceCard` per sentence, then `LessonVocabSection(entries: lesson.vocabulary)`. `LessonSentenceCard`: `Card` + centered `Column` (pinyin `bodyMedium` muted → hanzi `headlineSmall` bold in the red accent → Vietnamese `titleMedium`). Define the red accent once in the feature (light ≈ `0xFFD32F2F`, dark ≈ `0xFFEF9A9A`, chosen by `Theme.brightness`) with enough contrast. `LessonVocabSection`: `Card` with the header `l10n.lessonNewWordsTitle` (primary color) and a `Divider`. If there are entries, show one `Text.rich` per entry: word (red, bold) + ` (pinyin)` (bold; omitted when pinyin is blank) + `: meaning`. Otherwise show `l10n.lessonNoNewWords`. Keep each widget file under ~150 lines. Check text scale 2.0 and landscape by hand (AC20). Add the ARB keys listed below (en + vi). | ui-developer | 1 (interfaces only) | yes (with 2, 3, 5, 6) | AC2, AC3, AC6–AC12, AC14, AC15, AC20, AC21 | DONE |
| 5 | UI | **`LessonVideoPlayer`** (feature-local; do not import `features/clip_import`; copy the lifecycle pattern from `clip_preview_player.dart`). `StatefulWidget` with `WidgetsBindingObserver`. If `clipPath` is null or blank, or `File(clipPath).existsSync()` is false, show `_VideoUnavailable` and create **no** controller. Otherwise create `VideoPlayerController.file(File(path))` through an overridable `controllerFactory` parameter (same typedef shape as `VideoControllerFactory`, declared locally) and `initialize()`. If init fails → `_VideoUnavailable`. While initializing → a centered `CircularProgressIndicator`. When initialized → `AspectRatio(value.aspectRatio, VideoPlayer)` + `VideoProgressIndicator(allowScrubbing: true)` + a play/pause `IconButton` (tooltip/semantics `l10n.lessonPlay` / `l10n.lessonPause`, ≥ 48x48). Wrap this in `FittedBox`/`AspectRatio` inside the parent's max-height constraint so it never overflows. No autoplay. Pause on `paused`/`inactive` lifecycle. Dispose the controller and remove the observer in `dispose()`. `_VideoUnavailable`: rounded `surfaceContainerHighest` box, `Icons.videocam_off_outlined`, and `l10n.lessonVideoUnavailable`. | ui-developer | 1 (interfaces only) | yes (with 2, 3, 4, 6) | AC3, AC16, AC17, AC18, AC20 | DONE (round-1 review fix: M2 `FittedBox` on `_VideoUnavailable`, m1 scrub bar padding; round-2 review fix: m4 play/pause + scrub bar now share one `Row` instead of a stacked `Column`, cutting the controls cluster to ~48-52 dp tall) |
| 6 | UI | **"Learn this clip" entry on the Transcript screen.** `transcript_page.dart`: `TranscriptPage` passes `clipPath` to `TranscriptView({required String? clipPath})`. In the `success` and **non-empty** branch, render a `Column` with `Expanded(TranscriptTextView(...))` and a padded full-width `FilledButton(key: TranscriptView.learnButtonKey, child: Text(l10n.transcriptLearnButton))`. Its `onPressed` calls `context.push(AppRoutes.clipLesson, extra: (clipPath: clipPath, transcript: text) as ClipLessonArgs)` (import `app/app_routes.dart` only, as `clip_import_page.dart` does). Loading, empty and error branches are unchanged, with no button (AC5). Do not change `TranscriptCubit`/`TranscriptState`. Confirm that `test/features/clip_import/presentation/pages/clip_import_flow_test.dart` still passes (its stub returns an empty transcript, so no button). Add `transcriptLearnButton` (en + vi). | ui-developer | 1 | yes (with 2, 3, 4, 5) | AC1, AC5, AC19 | DONE |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

Parallelism: after item 1 lands, items 3, 4, 5 and 6 can run in parallel against the interfaces below. Item 2 also runs in parallel (spec Q1 resolved). Items 4, 5 and 6 belong to the same agent (ui-developer); a reasonable order is 5 → 4 → 6. No item edits a file owned by another item, except ARB files (append-only; ui-developer owns both of them after item 1).

Pipeline for `/dev-workflow`: architect (1) → api-developer (2) ∥ logic-developer (3) ∥ ui-developer (5, 4, 6) → code-reviewer → pr-creator. **test-engineer is skipped.**

## Interfaces agreed between layers
```dart
// ---- lib/core/config/app_config.dart (additions) ----
this.lessonModel = defaultLessonModel,                      // optional named ctor param
lessonModel: String.fromEnvironment('LESSON_MODEL', defaultValue: defaultLessonModel),
static const String defaultLessonModel = 'openai/gpt-oss-120b'; // spec Q1 (resolved)
final String lessonModel;
// transcriptionBaseUrl / transcriptionApiKey are reused as the Groq base URL / key (spec A10, Q9).

// ---- lib/core/error/failure.dart (additions) ----
// ---- Lesson ----
/// No (or blank) transcript was passed to the Lesson screen. Not retryable.
final class MissingTranscriptFailure extends Failure { const MissingTranscriptFailure(); }
/// The AI response was unusable: truncated, not JSON, wrong shape, no sentences,
/// or Groq 400 json_validate_failed.
final class LessonGenerationFailure extends Failure { const LessonGenerationFailure(); }
// failure_message.dart:
//   MissingTranscriptFailure() => l10n.errorMissingTranscript,
//   LessonGenerationFailure() => l10n.errorLessonGeneration,

// ---- lib/app/app_routes.dart (additions; file stays import-free) ----
/// Lesson screen. `extra` is a [ClipLessonArgs] record.
static const clipLesson = '/clip/lesson';
static const clipLessonSegment = 'clip/lesson';
// top-level, same file:
typedef ClipLessonArgs = ({String? clipPath, String transcript});

// ---- lib/app/router.dart (new sibling of the clip/transcript GoRoute) ----
GoRoute(
  path: AppRoutes.clipLessonSegment, // full path AppRoutes.clipLesson
  builder: (context, state) {
    final args = state.extra; // null after deep link / restoration -> spec FR8
    return switch (args) {
      final ClipLessonArgs a => LessonPage(clipPath: a.clipPath, transcript: a.transcript),
      _ => const LessonPage(clipPath: null, transcript: null),
    };
  },
),

// ---- lib/features/lesson/domain/entities/ ----
final class LessonSentence extends Equatable {
  const LessonSentence({required this.hanzi, required this.pinyin, required this.translation});
  final String hanzi;        // non-blank
  final String pinyin;       // tone marks, may be '' if the model omitted it
  final String translation;  // Vietnamese, may be ''
  @override List<Object?> get props => [hanzi, pinyin, translation];
}
final class VocabEntry extends Equatable {
  const VocabEntry({required this.word, required this.pinyin, required this.meaning});
  final String word;     // non-blank, as it appears in the transcript
  final String pinyin;   // may be '' -> UI omits " (pinyin)"
  final String meaning;  // non-blank, Vietnamese
  @override List<Object?> get props => [word, pinyin, meaning];
}
final class ClipLesson extends Equatable {
  const ClipLesson({required this.sentences, required this.vocabulary});
  final List<LessonSentence> sentences;  // non-empty (data layer guarantees)
  final List<VocabEntry> vocabulary;     // 0..kMaxVocabEntries, deduped, cleaned
  bool get hasVocabulary => vocabulary.isNotEmpty;
  @override List<Object?> get props => [sentences, vocabulary];
}
/// Client-side cap (spec A4). Lives in domain/entities/clip_lesson.dart.
const int kMaxVocabEntries = 10;

// ---- lib/features/lesson/domain/repositories/lesson_repository.dart ----
abstract interface class LessonRepository {
  /// Generates sentences (pinyin + Vietnamese) and vocabulary for a non-blank
  /// Mandarin [transcript] in one AI call. Never throws.
  /// Err: LessonGenerationFailure | NetworkFailure | TimeoutFailure
  ///    | UnauthorizedFailure | ForbiddenFailure | NotFoundFailure
  ///    | ValidationFailure | ServerFailure | UnknownFailure (incl. cancelled)
  Future<Result<ClipLesson>> generateLesson(
    String transcript, {
    CancellationSignal? cancellation,
  });
}

// ---- lib/features/lesson/data/datasources/lesson_prompt.dart ----
const String kLessonSourceLanguage = 'zh';   // spec A3
const String kLessonTargetLanguage = 'vi';   // spec A3
const String kLessonSystemPrompt = '...';    // spec "API contract" points 1-6
const Map<String, Object?> kLessonJsonSchema = { /* spec schema */ };

// ---- lib/features/lesson/data/datasources/lesson_api.dart ----
const String kChatCompletionsPath = '/chat/completions';
const Duration kLessonSendTimeout = Duration(seconds: 30);     // spec A7
const Duration kLessonReceiveTimeout = Duration(seconds: 90);  // spec A7
const int kLessonMaxCompletionTokens = 8192;                    // spec A7
const double kLessonTemperature = 0.2;                          // spec A7
class LessonApi {
  LessonApi(Dio dio, {required String baseUrl, required String apiKey, required String model});
  /// POST JSON chat completion. May throw DioException or FormatException.
  Future<ChatCompletionResponseDto> generate(String transcript, {CancelToken? cancelToken});
}

// ---- lib/features/lesson/data/models/chat_completion_response_dto.dart ----
@JsonSerializable(createToJson: false)
class ChatCompletionResponseDto { final List<ChatChoiceDto>? choices; }
@JsonSerializable(createToJson: false)
class ChatChoiceDto {
  final ChatMessageDto? message;
  @JsonKey(name: 'finish_reason') final String? finishReason;
}
@JsonSerializable(createToJson: false)
class ChatMessageDto { final String? content; }

// ---- lib/features/lesson/data/models/clip_lesson_dto.dart ----
@JsonSerializable(createToJson: false)
class ClipLessonDto { final List<LessonSentenceDto>? sentences; final List<VocabEntryDto>? vocabulary; }
@JsonSerializable(createToJson: false)
class LessonSentenceDto { final String? hanzi; final String? pinyin; final String? translation; }
@JsonSerializable(createToJson: false)
class VocabEntryDto { final String? word; final String? pinyin; final String? meaning; }
extension ClipLessonDtoMapper on ClipLessonDto {
  /// Applies spec FR10 cleaning. Returns a ClipLesson whose sentences may be
  /// empty; the repository turns "0 sentences" into LessonGenerationFailure.
  ClipLesson toEntity();
}

// ---- lib/features/lesson/data/repositories/lesson_repository_impl.dart ----
class LessonRepositoryImpl implements LessonRepository {
  LessonRepositoryImpl(LessonApi api, {Logger? logger});
}

// ---- lib/features/lesson/presentation/cubit/lesson_state.dart ----
enum LessonStatus { initial, loading, success, failure }
final class LessonState extends Equatable {
  const LessonState({this.status = LessonStatus.initial, this.lesson, this.failure});
  final LessonStatus status;
  final ClipLesson? lesson;   // non-null only when status == success
  final Failure? failure;     // non-null only when status == failure
  /// False for MissingTranscriptFailure (spec FR8) -> UI hides "Try again".
  bool get canRetry => failure != null && failure is! MissingTranscriptFailure;
  LessonState copyWith({
    LessonStatus? status,
    ClipLesson? Function()? lesson,
    Failure? Function()? failure,
  });
  @override List<Object?> get props => [status, lesson, failure];
}

// ---- lib/features/lesson/presentation/cubit/lesson_cubit.dart ----
class LessonCubit extends Cubit<LessonState> {
  LessonCubit({required LessonRepository repository, required String? transcript});
  /// Ignored while loading or after success.
  /// transcript null/blank -> failure(MissingTranscriptFailure), no repository call.
  /// else loading -> Ok: success(lesson) | Err: failure(f)
  Future<void> generate();
  /// Cancels the in-flight CancellationSignal, then super.close().
  @override Future<void> close();
}

// ---- lib/features/lesson/presentation/pages/lesson_page.dart ----
const double kLessonVideoMaxHeightFraction = 0.4;  // spec NFR7
class LessonPage extends StatelessWidget {
  const LessonPage({required this.clipPath, required this.transcript, super.key});
  final String? clipPath;
  final String? transcript;
}
class LessonView extends StatelessWidget {
  const LessonView({required this.clipPath, super.key});
  final String? clipPath;
}

// ---- lib/features/lesson/presentation/widgets/ ----
typedef LessonVideoControllerFactory = VideoPlayerController Function(String path);
class LessonVideoPlayer extends StatefulWidget {
  const LessonVideoPlayer({required this.clipPath, this.controllerFactory, super.key});
  final String? clipPath;                              // null/missing -> "Video unavailable"
  final LessonVideoControllerFactory? controllerFactory; // default VideoPlayerController.file
}
class LessonLoadingView extends StatelessWidget { const LessonLoadingView({super.key}); }
class LessonContentView extends StatelessWidget { const LessonContentView({required this.lesson, super.key}); final ClipLesson lesson; }
class LessonSentenceCard extends StatelessWidget { const LessonSentenceCard({required this.sentence, super.key}); final LessonSentence sentence; }
class LessonVocabSection extends StatelessWidget { const LessonVocabSection({required this.entries, super.key}); final List<VocabEntry> entries; }

// ---- lib/features/transcription/presentation/pages/transcript_page.dart (item 6) ----
class TranscriptView extends StatelessWidget {
  const TranscriptView({required this.clipPath, super.key});
  static const learnButtonKey = Key('transcript_learn_button');
  final String? clipPath;
}

// ---- DI (lib/app/di.dart, additions) ----
// // --- features/lesson ---
// ..registerLazySingleton<LessonApi>(() {
//     final config = getIt<AppConfig>();
//     return LessonApi(getIt(),
//         baseUrl: config.transcriptionBaseUrl,   // Groq, shared (spec A10)
//         apiKey: config.transcriptionApiKey,
//         model: config.lessonModel);
//   })
// ..registerLazySingleton<LessonRepository>(() => LessonRepositoryImpl(getIt(), logger: getIt()))
// // param1: transcript text (nullable); param2 unused.
// ..registerFactoryParam<LessonCubit, String?, void>(
//     (transcript, _) => LessonCubit(repository: getIt(), transcript: transcript));
```

ARB keys (en + vi; the vi copy is in brackets as a draft):
- Item 1: `errorMissingTranscript` ("There's no transcript to study. Go back and transcribe the clip again." / "Chưa có bản ghi để học. Hãy quay lại và chuyển giọng nói của clip một lần nữa."), `errorLessonGeneration` ("We couldn't prepare a lesson for this clip. Please try again." / "Không thể tạo bài học cho clip này. Vui lòng thử lại.").
- Item 4: `lessonTitle` ("Lesson" / "Bài học"), `lessonLoadingMessage` ("Preparing your lesson…" / "Đang chuẩn bị bài học…"), `lessonNewWordsTitle` ("New words" / "Từ mới"), `lessonNoNewWords` ("No new words in this clip." / "Clip này không có từ mới.").
- Item 5: `lessonVideoUnavailable` ("Video unavailable" / "Không phát được video"), `lessonPlay` ("Play" / "Phát"), `lessonPause` ("Pause" / "Tạm dừng").
- Item 6: `transcriptLearnButton` ("Learn this clip" / "Học từ clip này").

The vocabulary line `word (pinyin): meaning` is built with `TextSpan`s in the widget and is not localized (fixed punctuation, as in the reference).

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| LLM output quality: wrong pinyin, odd sentence splits, weak or basic vocabulary | Learner sees mistakes | Strong prompt with explicit rules, `temperature 0.2`. A Chinese-native model is a config change (`LESSON_MODEL`; alternatives in ADR-0004). User editing (deferred follow-up, spec Q3) is the long-term fix |
| Schema-valid but semantically empty or dirty output | Blank or garbled lesson | Strict `json_schema` plus client cleaning (FR10). 0 sentences → `LessonGenerationFailure` (AC14) |
| `gpt-oss` is a reasoning model: hidden reasoning tokens add latency and cost and can cause `finish_reason: length` | Slow responses or truncated JSON | `reasoning_effort: "low"`, `max_completion_tokens 8192`, receive timeout 90 s. Truncation maps to a clear retryable error |
| Groq best-effort / validation 400 `json_validate_failed` | Generation fails intermittently | Mapped to `LessonGenerationFailure` with "Try again" (AC11). Strict mode makes it rare |
| Prompt injection via spoken content in the clip | Model ignores the task or emits odd content | Transcript only in the `user` message. The system prompt says to treat it as data. The output is bound by schema and rendered as plain `Text` (no links, HTML or markdown) |
| Compiled-in Groq key now also used for chat (more abuse surface) | Cost exposure if a build leaks | Same dev-only rule and proxy release blocker (ADR-0003/0004). Key attached per request only |
| No cache: every Lesson screen visit costs a call (A9) | Repeated cost | Very low per call (estimated ≈ $0.003). Guard prevents duplicates within a screen. Caching is a follow-up together with persistence |
| Duplicated video-player code (lesson vs clip_import) | Two players to maintain | Kept small and feature-local. Shared extraction tracked as spec Q10 |
| Video and long content compete for space (landscape, text scale 2.0) | Overflow | Video max-height fraction (0.4) plus an `Expanded` scrolling lesson area. Manual check AC20 |
| Red hanzi on dark theme or low-contrast backgrounds | Accessibility | Brightness-dependent accent constant, checked by hand in light and dark |
| `extra` lost on deep link or state restoration | Screen opens with nothing | Router passes nulls → FR8 message plus "Video unavailable". No crash |
| No automated tests (user decision) | Regressions in cleaning, mapping or guards go unnoticed | Code review against the ACs and the manual checklist below. Tests can be added in a follow-up |

## Verification
- Commands: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` (existing suite only), `flutter build apk --debug --dart-define-from-file=config/dev.json`. Add `LESSON_MODEL` to your local `config/dev.json`, or rely on the default.
- Manual checks (Android and iOS, real `config/dev.json` with `GROQ_API_KEY`):
  1. Import a short Chinese-speech `.mp4` → transcript → "Learn this clip" → video at top, "Preparing your lesson…" → sentence cards (pinyin / red hanzi / Vietnamese) and "New words" list (AC1–AC3).
  2. Play/pause and scrub the video while the lesson loads and after it loads. Send the app to the background → playback pauses (AC3, AC18).
  3. Silent clip → Transcript shows "No speech found" and no "Learn this clip" button (AC5).
  4. Push `/clip/lesson` with no `extra` (temporary debug link or `initialLocation`) → "no transcript to study", no retry, "Video unavailable", no network call in the logs (AC6, AC16).
  5. Airplane mode on the Lesson screen → "no connection" + "Try again" → network on → retry → lesson (AC7).
  6. Wrong `GROQ_API_KEY` → localized error, no raw message (AC9).
  7. Temporarily set `LESSON_MODEL` to a nonexistent id → localized error (404 → not found), no crash.
  8. Very short clip (one word) → one sentence card, possibly "No new words in this clip" (AC12, AC15).
  9. Go back during "Preparing your lesson…" → no crash, no "emit after close" (AC17). Go back after success → Transcript still shown, no new transcription request in the logs (AC19).
  10. Largest system font plus landscape → no overflow, video ≤ ~40% height, everything reachable by scrolling (AC20).
  11. Vietnamese and English device locales → UI chrome localized, lesson content unchanged (AC21).
  12. Check the logs: no transcript, AI content, key or headers are logged (NFR2).
