# ADR-0003: Transcription API integration (Groq)

- **Date:** 2026-12-05
- **Status:** Accepted. Partially superseded by ADR-0005 (§5 mp4-only pre-check; §10 Transcript screen and `features/transcription` isolation: the module is folded into `features/lesson`).
- **Task:** TASK-002 (plan item #1)

> **Revision (2026-12-05):** the provider was switched from OpenAI to Groq
> per explicit user instruction, using a Groq API key the user supplied
> directly. Groq exposes an OpenAI-compatible `/audio/transcriptions`
> endpoint, so the wire contract, error-mapping shape and client code are
> unchanged apart from the base URL, model id and env var names. The
> rest of this ADR is written for Groq; see "Alternatives considered"
> for why OpenAI was the original pick.

## Context
TASK-002 sends a picked clip to a speech-to-text service and shows the raw transcript. It is the app's first network feature, so it also adds the deferred network foundation from ADR-0001 (`dio`, `json_serializable`, `build_runner`, the Dio client and the error mapper). The principal developer originally chose OpenAI (spec Q1) and a dev-only compiled-in key (spec Q2); the provider was then switched to Groq by explicit user instruction. The app has no backend and no user accounts.

## Decision
1. **Provider and model:** Groq Audio Transcriptions (OpenAI-compatible), `POST {GROQ_BASE_URL}/audio/transcriptions` (default `https://api.groq.com/openai/v1`). The request is multipart with `file`, `model` and `language=zh`. The call is synchronous and the response is `{"text": ...}`, of which only `text` is read. The model comes from `TRANSCRIPTION_MODEL` (default `whisper-large-v3-turbo`, Groq's fast multilingual Whisper model; Chinese is supported). `whisper-large-v3` is available for higher accuracy at higher latency/cost if needed later.
2. **API key is dev-only:** `GROQ_API_KEY` is read by `AppConfig.fromEnvironment()` from `--dart-define-from-file=config/dev.json`. `config/*.json` is git-ignored, and only `config/dev.example.json` (empty key) is committed. A key compiled into the binary can be extracted from the APK/IPA. **A backend proxy that holds the key and authenticates the app is required before any public release.** Until then, builds with a real key must not be distributed outside the team.
3. **The key is attached per request, never globally:** `buildDio(AppConfig)` has no auth interceptor. `TranscriptionApi` sends `Authorization: Bearer …` in the `Options` of the transcription request only. It also uses an absolute URL built from `transcriptionBaseUrl`, so the shared `Dio` (whose `baseUrl` is `AppConfig.baseUrl`) never carries the key to another host.
4. **No sensitive logging:** the debug-only `LogInterceptor` logs no headers and no bodies. Repositories log only error types, never paths, file names, transcript text, the key or response bodies.
5. **Client-side pre-checks, with no network call:** in order, the file exists (`ClipNotFoundFailure`), the extension is in `{'mp4'}` (`UnsupportedTranscriptionFormatFailure`), and the size is ≤ `25 * 1000 * 1000` bytes (`ClipTooLargeFailure`). `mp4` is the intersection of TASK-001's formats `{mp4, mov, m4v}` and Groq's accepted types. The decimal 25 MB limit is a conservative reading of Groq's free-tier limit. The file is streamed with `MultipartFile.fromFile` and never loaded into memory.
6. **Error mapping in two steps:** provider-specific statuses are pre-mapped in `TranscriptionRepositoryImpl`: 413 → `ClipTooLargeFailure`, 415 or 400 with "file format" in `error.message` → `UnsupportedTranscriptionFormatFailure`. Everything else goes to the generic `core/network/dio_error_mapper.dart` (401/403/404/400/422/5xx/429, timeouts including `transformTimeout`, connection errors, cancel). The three new failures get their own copy because the existing TASK-001 failures promise MOV/M4V and 200 MB.
7. **Timeouts:** the global Dio defaults stay at connect 15 s / receive 20 s. The transcription request overrides them per request with send 120 s and receive 180 s (`kTranscriptionSendTimeout`, `kTranscriptionReceiveTimeout`).
8. **Cancellation via `CancellationSignal`:** Cubits must not import `dio`, so `core/cancellation/cancellation_signal.dart` is a pure-Dart handle (`isCancelled`, `whenCancelled`, idempotent `cancel()`). `TranscriptCubit` creates one per request and cancels it in `close()`. The repository bridges `whenCancelled` to a Dio `CancelToken`. A cancelled call yields `Err(UnknownFailure())`, which the closed Cubit never emits.
9. **No automatic retry:** the request is a costly upload. Retrying happens only through the user's "Try again".
10. **Feature isolation:** `features/transcription` takes a plain `String?` clip path. `app/router.dart` converts TASK-001's `ImportedClip` extra to `.path`, so the feature never imports `features/clip_import`. This resolves ADR-0002 §6 (route `extra` was chosen over a shared session repository).
11. **Android:** `android.permission.INTERNET` is added to the main manifest. Before this, only the debug and profile manifests had it, so release builds could not reach the API.

## Consequences
- The feature works end to end in dev builds with a personal key. It cannot ship publicly until the proxy exists.
- Groq's 25 MB / mp4-only limits are much tighter than TASK-001's 200 MB / mp4+mov+m4v import. Many valid imports get a clear localized error instead of a transcript (spec Q12).
- Each visit to the Transcript screen costs one API call. There is no caching.
- Format errors detected from the 400 message text are fragile. The client extension check is the primary guard. If the message changes, the error degrades to `ValidationFailure`, which is still a localized message.
- `json_serializable`/`build_runner` are now part of the build. `*.g.dart` files are not committed, so fresh clones must run `dart run build_runner build --delete-conflicting-outputs`.
- Groq has not published a deprecation date for `whisper-large-v3-turbo`/`whisper-large-v3`. Unlike the original OpenAI pick, there is no known forced migration date to track here.

## Alternatives considered
- **OpenAI Audio Transcriptions (original decision, spec Q1):** this ADR originally picked OpenAI's `gpt-4o-transcribe`. OpenAI's docs (checked 2026-12-05) mark `gpt-4o-transcribe`, `gpt-4o-mini-transcribe` and `whisper-1` as deprecated, with shutdown on **2027-02-26**. The provider was switched to Groq before that became relevant.
- **Backend proxy now:** this is the correct long-term setup, but it is out of scope (spec Q2). It is recorded here as a release blocker.
- **Global auth interceptor on the shared `Dio`:** this would send the Groq key to every host the app ever calls, so it was rejected.
- **Secure storage for the key:** this does not help when the key is compiled in. It becomes relevant once a proxy issues per-user tokens.
- **Passing a Dio `CancelToken` through the domain:** this would break the dependency rule (Cubits and domain without `dio`), so it was rejected in favor of `CancellationSignal`.
- **Client-side audio extraction or compression** to fit 25 MB and accept mov/m4v: this needs native or FFmpeg dependencies, so it is deferred to a possible follow-up (spec Q12).
- **Automatic retry with backoff:** this repeats a costly upload without user intent, so it was rejected.
