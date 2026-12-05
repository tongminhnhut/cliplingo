# Plan — TASK-002

Package name: `cliplingo` (imports `package:cliplingo/...`). Feature module: `lib/features/transcription/`. Branch: `feature/TASK-002-transcribe-transcript`.

> Revision 2 (2026-12-05): TASK-001 is merged into `main` and this branch builds on the real foundation files (`lib/app/*`, `lib/core/*`, ARB files). The former item 0 (shared foundations) and item 6 (TEST) are removed. Q1/Q2/Q3 are resolved, so item 3 (API) is unblocked. **No test files are written in this task** (user instruction). Existing tests must still compile and pass (spec A13).

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Network foundations + `transcription` skeleton.** `flutter pub add dio json_annotation` and `flutter pub add --dev build_runner json_serializable` (no hand-written versions). `AppConfig` (`lib/core/config/app_config.dart`): add `openAiBaseUrl` (`OPENAI_BASE_URL`, default `https://api.openai.com/v1`), `openAiApiKey` (`OPENAI_API_KEY`, default `''`), `transcriptionModel` (`TRANSCRIPTION_MODEL`, default `gpt-4o-transcribe`); keep `baseUrl`/`flavor`. Update `config/dev.example.json` with these keys (key value empty). `core/network/dio_client.dart`: `buildDio(AppConfig)` per template **without** the token interceptor; any `LogInterceptor` only when `!kReleaseMode` and with `requestBody: false, responseBody: false, requestHeader: false, responseHeader: false`. `core/network/dio_error_mapper.dart`: template mapper as-is (no OpenAI specifics). `core/error/failure.dart`: add `ClipNotFoundFailure`, `ClipTooLargeFailure`, `UnsupportedTranscriptionFormatFailure`; extend `failure_message.dart` and add their ARB keys (en + vi). `core/cancellation/cancellation_signal.dart`. Feature skeleton (all files in "Interfaces"; method bodies `throw UnimplementedError()`). DI in `lib/app/di.dart`. Add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml` (currently missing). ADR `docs/adr/0003-transcription-api-integration.md`: OpenAI provider and model (incl. spec Q13 deprecation note), dev-only key in `config/dev.json` and **backend proxy required before any public release**, key sent per request (not on shared `Dio`), 25 MB / mp4-only pre-checks, timeouts, cancellation via `CancellationSignal`, no auto-retry. Run `flutter analyze` and `flutter test` (existing suite). | architect | – (TASK-001 merged) | no | AC11, AC14 | DONE |
| 2 | LOGIC | **`TranscriptCubit` + `TranscriptState`** per "Interfaces". `transcribe()`: guard (ignore while `loading` or after `success`). `clipPath` null/blank → emit `failure` with `ClipNotFoundFailure` and do **not** call the repository. Otherwise emit `loading` (clear failure), create a new `CancellationSignal`, await `repository.transcribe(...)`, then `if (isClosed) return;`, then `Ok` → `success` + transcript, `Err` → `failure` + failure (transcript stays null). `close()` cancels the active signal, then `super.close()`. | logic-developer | 1 | yes (with 3, 4) | AC1–AC3, AC5–AC12, AC14 | DONE |
| 3 | API | **Data layer (OpenAI).** Wire contract: spec "API contract". `TranscriptionApi.transcribe(filePath, {cancelToken})`: `FormData.fromMap({'file': await MultipartFile.fromFile(filePath, filename: p.basename(filePath)), 'model': model, 'language': kTranscriptionLanguage})`, `POST '$baseUrl/audio/transcriptions'` (absolute URL) with `Options(headers: {'Authorization': 'Bearer $apiKey'}, sendTimeout: kTranscriptionSendTimeout, receiveTimeout: kTranscriptionReceiveTimeout)` and `cancelToken`; returns `TranscriptionResponseDto.fromJson(response.data!)` — avoid `!`, treat a non-map body as a `FormatException`. Use `package:path` only if already transitively available as a direct dep; otherwise take the substring after the last `/` (do not add a package just for this). DTO: `@JsonSerializable(createToJson: false)`, single nullable `text`; unknown fields (`usage`) ignored. `toEntity()` throws `FormatException` when `text` is null and trims it. `TranscriptionRepositoryImpl`, in this order, each without a network call: path missing (`fileExists`) → `Err(ClipNotFoundFailure())`; extension (lower-case, after last `.`) not in `kTranscriptionExtensions` → `Err(UnsupportedTranscriptionFormatFailure())`; `fileSize(path) > kMaxTranscriptionFileBytes` → `Err(ClipTooLargeFailure())`; signal already cancelled → `Err(UnknownFailure())`. Then bridge `CancellationSignal.whenCancelled` → `CancelToken.cancel()` and call the API inside `_guard`. `_guard` on `DioException` with a response: 413 → `ClipTooLargeFailure`; 415 → `UnsupportedTranscriptionFormatFailure`; 400 whose `error.message` contains `file format` (case-insensitive) → `UnsupportedTranscriptionFormatFailure`; else `mapDioException(e)`. Anything else (incl. `FormatException`) → log type only (no body/path/text/key) → `UnknownFailure`. Run build_runner. | api-developer | 1 | yes (with 2, 4) | AC1, AC5–AC13 | DONE |
| 4 | UI | **Transcript screen.** `TranscriptPage({required String? clipPath})` → `BlocProvider(create: (_) => getIt<TranscriptCubit>(param1: clipPath)..transcribe())` → `const TranscriptView()`. `TranscriptView`: `Scaffold` + `AppBar(title: Text(l10n.transcriptTitle))` + `SafeArea`, with an exhaustive `switch (state.status)`: `initial`/`loading` → `TranscriptLoadingView` (spinner + `l10n.transcriptLoadingMessage`); `success` → `state.isEmptyTranscript` ? `EmptyView(message: l10n.transcriptEmptyMessage)` : `TranscriptTextView(text: ...)`; `failure` → `ErrorView(message: (state.failure ?? const UnknownFailure()).toMessage(context.l10n), onRetry: cubit.transcribe)`. `TranscriptTextView`: `SingleChildScrollView` + padded `Text(text, style: textTheme.bodyLarge)` (plain, not selectable, spec A9). Add ARB keys (en + vi, list below). | ui-developer | 1 (interfaces only) | yes (with 2, 3) | AC1, AC2, AC4–AC12, AC15 | DONE |
| 5 | ARCH | **Wire import → transcript.** `lib/app/app_routes.dart`: replace `clipNext`/`clipNextSegment` with `clipTranscript = '/clip/transcript'` and `clipTranscriptSegment = 'clip/transcript'` (update doc comments). `lib/app/router.dart`: the sub-route builds `TranscriptPage(clipPath: switch (state.extra) { final ImportedClip c => c.path, final String p => p, _ => null })`. `clip_import_page.dart` `_handleConfirmed`: push `AppRoutes.clipTranscript` (keep `extra: state.clip`). Delete `lib/core/widgets/coming_soon_page.dart` and the `comingSoonTitle`/`comingSoonMessage` ARB keys (en + vi); update `lib/core/README.md` if it mentions the page. In `test/app/router_test.dart` and `test/features/clip_import/presentation/pages/clip_import_flow_test.dart`, make only the reference updates needed so the existing suite compiles and passes (e.g. `AppRoutes.clipNext` → `clipTranscript`, `ComingSoonPage` → `TranscriptPage`, register a stub `TranscriptCubit` factory in DI setup if the flow test now builds the page). No new test cases (spec A13). Run `flutter analyze` and `flutter test`. | architect | 1, 4 | no | AC16 | DONE |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

Parallelism: after item 1 lands, items 2 (LOGIC), 3 (API) and 4 (UI) can run in parallel against the interfaces below. Item 5 runs last.

## Interfaces agreed between layers
```dart
// ---- lib/core/error/failure.dart (additions) ----
/// No clip path given, or the file no longer exists.
final class ClipNotFoundFailure extends Failure { const ClipNotFoundFailure(); }
/// Over the transcription provider's upload limit (client check or HTTP 413).
final class ClipTooLargeFailure extends Failure { const ClipTooLargeFailure(); }
/// The provider cannot transcribe this file type (client check, 415, or 400 "file format").
final class UnsupportedTranscriptionFormatFailure extends Failure {
  const UnsupportedTranscriptionFormatFailure();
}
// Existing failures used as-is: NetworkFailure, TimeoutFailure, UnauthorizedFailure,
// ForbiddenFailure, NotFoundFailure, ValidationFailure, ServerFailure, UnknownFailure.
// Do NOT reuse UnsupportedClipFailure / ClipExceedsLimitFailure (their copy is TASK-001-specific).

// ---- lib/core/cancellation/cancellation_signal.dart (pure Dart, no dio) ----
final class CancellationSignal {
  bool get isCancelled;
  Future<void> get whenCancelled;   // completes once on cancel()
  void cancel();                    // idempotent
}

// ---- lib/core/config/app_config.dart (additions; keep baseUrl, flavor) ----
final String openAiBaseUrl;       // String.fromEnvironment('OPENAI_BASE_URL', defaultValue: 'https://api.openai.com/v1')
final String openAiApiKey;        // String.fromEnvironment('OPENAI_API_KEY')  — never log
final String transcriptionModel;  // String.fromEnvironment('TRANSCRIPTION_MODEL', defaultValue: 'gpt-4o-transcribe')

// ---- lib/core/network/dio_client.dart ----
Dio buildDio(AppConfig config); // template BaseOptions, no auth interceptor

// ---- lib/features/transcription/domain/entities/transcript.dart ----
final class Transcript extends Equatable {
  const Transcript({required this.text});
  final String text;        // already trimmed by the data layer; may be ''
  bool get isEmpty => text.isEmpty;
  @override
  List<Object?> get props => [text];
}

// ---- lib/features/transcription/domain/repositories/transcription_repository.dart ----
abstract interface class TranscriptionRepository {
  /// Uploads the local clip at [clipPath] and returns its transcript.
  /// Never throws.
  /// Err: ClipNotFoundFailure | ClipTooLargeFailure | UnsupportedTranscriptionFormatFailure
  ///    | NetworkFailure | TimeoutFailure | UnauthorizedFailure | ForbiddenFailure
  ///    | NotFoundFailure | ValidationFailure | ServerFailure | UnknownFailure (incl. cancelled, parse error)
  Future<Result<Transcript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
  });
}

// ---- lib/features/transcription/data/datasources/transcription_api.dart ----
const Duration kTranscriptionSendTimeout = Duration(seconds: 120);    // spec A6
const Duration kTranscriptionReceiveTimeout = Duration(seconds: 180); // spec A6
const String kTranscriptionLanguage = 'zh';                           // spec A12
const String kTranscriptionPath = '/audio/transcriptions';
class TranscriptionApi {
  TranscriptionApi(
    Dio dio, {
    required String baseUrl,   // AppConfig.openAiBaseUrl
    required String apiKey,    // AppConfig.openAiApiKey
    required String model,     // AppConfig.transcriptionModel
  });
  /// POST multipart {file, model, language}. May throw DioException or FormatException.
  Future<TranscriptionResponseDto> transcribe(String filePath, {CancelToken? cancelToken});
}

// ---- lib/features/transcription/data/models/transcription_response_dto.dart ----
@JsonSerializable(createToJson: false)
class TranscriptionResponseDto {
  const TranscriptionResponseDto({this.text});
  factory TranscriptionResponseDto.fromJson(Map<String, dynamic> json);
  final String? text;   // OpenAI `text`; `usage` and other fields ignored
}
extension TranscriptionResponseDtoMapper on TranscriptionResponseDto {
  Transcript toEntity(); // text == null -> throw FormatException; Transcript(text: text.trim())
}

// ---- lib/features/transcription/data/repositories/transcription_repository_impl.dart ----
const Set<String> kTranscriptionExtensions = {'mp4'};        // spec A11
const int kMaxTranscriptionFileBytes = 25 * 1000 * 1000;     // spec A7
class TranscriptionRepositoryImpl implements TranscriptionRepository {
  TranscriptionRepositoryImpl(
    TranscriptionApi api, {
    bool Function(String path)? fileExists, // default: (p) => File(p).existsSync()
    int Function(String path)? fileSize,    // default: (p) => File(p).lengthSync()
    Logger? logger,
  });
}

// ---- lib/features/transcription/presentation/cubit/transcript_state.dart ----
enum TranscriptStatus { initial, loading, success, failure }

final class TranscriptState extends Equatable {
  const TranscriptState({
    this.status = TranscriptStatus.initial,
    this.transcript,   // non-null only when status == success
    this.failure,      // non-null only when status == failure
  });
  final TranscriptStatus status;
  final Transcript? transcript;
  final Failure? failure;

  bool get isEmptyTranscript =>
      status == TranscriptStatus.success && (transcript?.isEmpty ?? true);

  TranscriptState copyWith({
    TranscriptStatus? status,
    Transcript? Function()? transcript,
    Failure? Function()? failure,
  });
  @override
  List<Object?> get props => [status, transcript, failure];
}

// ---- lib/features/transcription/presentation/cubit/transcript_cubit.dart ----
class TranscriptCubit extends Cubit<TranscriptState> {
  TranscriptCubit({
    required TranscriptionRepository repository,
    required String? clipPath,
  });

  /// Ignored while status == loading or status == success.
  /// clipPath null/blank -> failure(ClipNotFoundFailure), no repository call.
  /// else loading -> Ok(t): success(transcript: t) | Err(f): failure(failure: f)
  Future<void> transcribe();

  /// Cancels the in-flight CancellationSignal, then super.close().
  @override
  Future<void> close();
}

// ---- DI (lib/app/di.dart, additions) ----
// ..registerLazySingleton<Dio>(() => buildDio(getIt()))
// // --- features/transcription ---
// ..registerLazySingleton<TranscriptionApi>(() {
//     final config = getIt<AppConfig>();
//     return TranscriptionApi(getIt(),
//         baseUrl: config.openAiBaseUrl, apiKey: config.openAiApiKey, model: config.transcriptionModel);
//   })
// ..registerLazySingleton<TranscriptionRepository>(
//     () => TranscriptionRepositoryImpl(getIt(), logger: getIt()))
// ..registerFactoryParam<TranscriptCubit, String?, void>(
//     (clipPath, _) => TranscriptCubit(repository: getIt(), clipPath: clipPath));

// ---- Route (lib/app/router.dart, item 5) ----
// GoRoute(path: AppRoutes.clipTranscriptSegment, builder: (context, state) => TranscriptPage(
//     clipPath: switch (state.extra) { final ImportedClip c => c.path, final String p => p, _ => null }));
```

ARB keys (en + vi). Already present on `main` and reused: `actionTryAgain`, `errorNoConnection`, `errorTimeout`, `errorSessionExpired`, `errorForbidden`, `errorNotFound`, `errorInvalidInput`, `errorGeneric`. New in item 1: `errorClipNotFound`, `errorClipTooLargeToTranscribe` (mention 25 MB), `errorTranscriptionUnsupportedFormat` (mention MP4). New in item 4: `transcriptTitle`, `transcriptLoadingMessage`, `transcriptEmptyMessage`. Removed in item 5: `comingSoonTitle`, `comingSoonMessage`.

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| OpenAI key compiled into the app via `--dart-define` | Key can be extracted from the APK/IPA and abused, which costs money | Dev-only (Q2 resolved). ADR 0003 requires a backend proxy before any public release. Key only in per-request headers, never logged |
| OpenAI 25 MB limit vs TASK-001's 200 MB import limit; `.mov`/`.m4v` not accepted | Many valid imports cannot be transcribed | Client pre-checks give clear messages without uploading (AC9, AC10). Product decision in spec Q12 |
| `gpt-4o-transcribe` deprecated, shutdown 2027-02-26 | Feature stops working after that date | Model is configurable (`TRANSCRIPTION_MODEL`). Switching to `gpt-transcribe` also needs `languages[]` instead of `language` (spec Q13) |
| OpenAI "bad file format" 400 has no stable error `code` | Detection by message substring is fragile | Client extension check is the primary guard; substring match is a fallback; otherwise it degrades to `ValidationFailure` (still a localized error) |
| Large uploads over a slow or cellular connection exceed timeouts | Frequent `TimeoutFailure` | Per-request timeouts (A6); 25 MB cap bounds upload size; clear retry |
| App backgrounded during upload (iOS suspends sockets) | Request fails mid-way | Results in Network/Timeout failure → "Try again". Background upload is out of scope |
| Auto-start re-transcribes on every visit (A2) | Repeated API cost | Guard prevents duplicate calls within one screen. Caching is out of scope |
| Leaking an upload after the screen closes | Wasted bandwidth/cost; emit-after-close errors | `CancellationSignal` cancelled in `close()` → `CancelToken`; `isClosed` check |
| Removing `clipNext`/`ComingSoonPage` breaks existing TASK-001 tests | `flutter test` fails | Item 5 updates only the references in the two affected test files (spec A13) |
| Missing `INTERNET` permission in the main Android manifest | Release builds cannot reach the API (debug works, which hides it) | Added in item 1 |
| No automated tests for this feature (user decision) | Regressions in mapping/guards go unnoticed | Code review against spec ACs; optional manual checks below. Tests can be added in a follow-up task |
| CJK rendering of Chinese transcripts | Missing glyphs on some devices | Platform default fonts cover CJK on Android/iOS |

## Verification
- Commands to run: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` (existing suite only), `flutter build apk --debug --dart-define-from-file=config/dev.json` (copy `config/dev.example.json` → `config/dev.json` and fill in a real `OPENAI_API_KEY` first).
- Optional manual checks (not a deliverable; Android and iOS with a real `config/dev.json`):
  1. Import a short Chinese-speech `.mp4` → "Use this clip" → spinner + "Transcribing…" → transcript (AC1, AC2, AC16).
  2. Long transcript scrolls; largest system font has no overflow (AC4).
  3. Silent clip → "No speech found" (AC5).
  4. Airplane mode → "no connection" → network on → "Try again" → transcript (AC6).
  5. Wrong `OPENAI_API_KEY` → localized error, no raw message (AC12).
  6. A `.mov` clip or an `.mp4` > 25 MB → localized format / size error with no request in the logs (AC9, AC10).
  7. Navigate back during loading → no crash, no "emit after close" (AC14).
  8. Vietnamese device locale → all UI strings in Vietnamese (AC15).
