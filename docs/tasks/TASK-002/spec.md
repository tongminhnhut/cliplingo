# TASK-002: Transcribe a clip and show the raw transcript

> Revision 2 (2026-12-05): TASK-001 is merged into `main` (PR #1, `0fcfe8b`/`46b2cd3`). Q1, Q2 and Q3 are resolved by the user. Tests are out of scope for this task (user instruction). Defaults picked for the former Q4–Q11 are marked **[default]** under Assumptions so the user can override them.

## Goal
A ClipLingo learner who has picked a clip wants to see what is said in it. This task sends the clip file to the OpenAI audio transcription API and shows the returned transcript as plain text on a new **Transcript** screen. This is the second step of the pipeline (import → **transcribe** → transform → vocab → definitions), and it is the app's first network feature. Later steps will read the transcript text.

## Requirements
### Functional
- FR1: The **Transcript** screen receives a local clip file path as input (A1). It does not pick files itself. It is reached from TASK-001's "Use this clip" action.
- FR2: When the screen opens with a clip path, transcription starts automatically (A2). The screen shows an indeterminate spinner with a localized "Transcribing…" message for as long as the request takes.
- FR3: The app uploads the clip file to `POST {OPENAI_BASE_URL}/audio/transcriptions` (see API contract) and waits for the transcript.
- FR4: On success, the screen shows the transcript as **raw plain text**, exactly as the API returned it except for trimming leading and trailing whitespace. The text is scrollable when it is long. Line breaks from the API are kept. There is no formatting, segmentation, timestamps, speaker labels or editing.
- FR5: If the API returns an empty or whitespace-only transcript, for example for a silent clip, the screen shows a distinct localized empty state ("No speech found in this clip"). This is not an error.
- FR6: If transcription fails, the screen shows a localized error message for the failure type and a "Try again" action that re-runs the transcription for the same clip. The failure types are: no connection, timeout, server error / rate limit, file too large, unsupported format, file missing, unauthorized, or unknown.
- FR7: While a transcription request is running, further start/retry calls are ignored. Only one request runs at a time per screen.
- FR8: If the user leaves the screen while the request is running, the request is cancelled (NFR3) and no state is emitted after the screen is closed.
- FR9: If the screen opens without a clip path, or the file at the path no longer exists, no API call is made and a localized "clip not found" error is shown. "Try again" re-checks the file.
- FR10: Before uploading, the repository rejects clips the provider cannot accept, without any network call: extension not in the provider-compatible set (A11) → "format not supported"; file size over the provider limit (A7) → "clip is too large".

### Non-functional
- NFR1 (memory): The clip is streamed from disk as multipart (`MultipartFile.fromFile`) and is never loaded fully into memory.
- NFR2 (security): No API keys or secrets in Dart source. `OPENAI_API_KEY` comes from `--dart-define-from-file=config/dev.json` (`config/*.json` is git-ignored, `.gitignore` lines 39–41). This is a **dev-only** arrangement: a key compiled into the app can be extracted from the binary. ADR 0003 must state that a backend proxy is required before any public release (Q2 resolved). The `Authorization` header is attached only to the transcription request, never to the shared `Dio` base options, so it cannot leak to other hosts.
- NFR3 (cost and network): Cancel the in-flight upload/request when the Cubit closes. The Cubit must not import `dio`, so cancellation goes through a pure-Dart abstraction (`CancellationSignal`, see plan Interfaces).
- NFR4 (timeouts): Transcription calls use longer per-request send/receive timeouts than the global Dio defaults (A6).
- NFR5 (privacy): The clip leaves the device for the first time in this app. Do not log file paths, file names, request bodies, transcript text, the API key or auth headers. Any Dio `LogInterceptor` must not log bodies or headers.
- NFR6 (localization): All visible strings live in `app_en.arb` and `app_vi.arb`. The transcript text itself is shown as returned and is not translated.
- NFR7 (accessibility): The transcript text scales with the system text size up to 2.0 without overflow. The "Try again" button has a tap target of at least 48x48 (the existing `ErrorView` `FilledButton` satisfies this).
- NFR8 (architecture): Follows `project-conventions`. The repository returns `Result<T>` and never throws. The Cubit imports only domain code and `core/error`. Generic `DioException` mapping lives in `core/network/dio_error_mapper.dart`; OpenAI-specific status codes (413/415/400-format) are pre-mapped in `TranscriptionRepositoryImpl`.
- NFR9 (platforms): Android and iOS. `android.permission.INTERNET` is **missing** from `android/app/src/main/AndroidManifest.xml` (only the debug/profile manifests have it) and must be added, otherwise release builds cannot reach the API.

### Out of scope
- Writing or extending automated tests (user instruction for this task). Existing tests must still compile and pass; see A13.
- Speaker diarization, timestamps or segment UI, word-level highlighting, synced playback.
- Editing, copying/sharing, translating or saving the transcript.
- Persisting or caching transcripts. Re-opening the screen transcribes again.
- Client-side audio extraction or transcoding from video. The file is sent as-is.
- Upload progress percentage.
- A backend proxy for the API key (required before public release, tracked in ADR 0003 only).
- Language-pair selection UI.
- Login, accounts and token refresh.

## Acceptance criteria
- **AC1 (happy path)** — Given the Transcript screen is opened with the path of an existing `.mp4` clip ≤ 25 MB and the API returns a transcript, when the request completes, then the loading state disappears and the transcript text is shown, trimmed, with its line breaks kept.
- **AC2 (loading)** — Given the Transcript screen is opened with a valid clip path, when the request is in flight, then a progress indicator and the localized "Transcribing…" message are shown, and no transcript or error is visible.
- **AC3 (re-entry guard)** — Given a transcription is in flight, when `transcribe()` or "Try again" is triggered again, then no second API request is sent.
- **AC4 (long text)** — Given the API returns a transcript longer than the screen, when it is displayed, then the user can scroll to read all of it, and with text scale 2.0 there is no overflow.
- **AC5 (empty transcript)** — Given the API returns `{"text": ""}` or whitespace only, when the request completes, then the localized "No speech found" empty state is shown instead of a blank screen, and no error is shown.
- **AC6 (no connection)** — Given the device is offline, when transcription runs, then a localized "no connection" error with "Try again" is shown. Tapping "Try again" after reconnecting shows the transcript.
- **AC7 (timeout)** — Given the server does not respond within the transcription timeout, when the timeout fires, then a localized "timed out" error with "Try again" is shown.
- **AC8 (server error / rate limit)** — Given the API returns 5xx or 429, when the request completes, then a generic localized error with "Try again" is shown. The raw server message is never shown.
- **AC9 (file too large)** — Given the clip file is larger than 25 MB (client check, no upload attempted), or the API responds 413, when transcription runs, then a localized "clip is too large to transcribe" error is shown.
- **AC10 (unsupported format)** — Given the clip extension is not in the provider-compatible set (`.mov`, `.m4v`; client check, no upload attempted), or the API responds 415, or 400 with an error message about the file format, when transcription runs, then a localized "format not supported for transcription" error is shown.
- **AC11 (clip missing)** — Given the screen is opened with no clip path, or with a path whose file does not exist, when the screen loads, then no API call is made and a localized "clip not found" error is shown.
- **AC12 (unauthorized)** — Given the API returns 401 (bad or missing `OPENAI_API_KEY`) or 403, when the request completes, then a localized error is shown. It must not crash or show the raw response.
- **AC13 (malformed response)** — Given the API returns 200 with a body that has no `text` field, when it is parsed, then a generic localized error is shown, and the parse error is logged without the body.
- **AC14 (leave during request)** — Given a transcription is in flight, when the user navigates back, then the request is cancelled and no state is emitted after close (no "emit after close" error).
- **AC15 (localization)** — Given the device locale is Vietnamese, when any state of the Transcript screen is shown, then all UI strings (not the transcript itself) are in Vietnamese. With English, they are in English.
- **AC16 (navigation)** — Given a clip is selected on the Import screen, when the user taps "Use this clip", then the Transcript screen opens for that clip (replacing the `ComingSoonPage` placeholder).

## Affected code
State of the repository: `main` includes TASK-001 (feature `clip_import`, `app/`, `core/`, l10n, `very_good_analysis`). This branch is fast-forwarded onto it. `pubspec.yaml` has no `dio`, `json_annotation`, `build_runner` or `json_serializable` yet (deferred to this task by ADR-0001 "Deferred").

| Path | Status (new/changed/reused) | Note |
|---|---|---|
| `pubspec.yaml` | changed | add `dio`, `json_annotation`; dev `build_runner`, `json_serializable` |
| `analysis_options.yaml` | reused | already excludes `**/*.g.dart` |
| `lib/core/config/app_config.dart` | changed | add `openAiBaseUrl`, `openAiApiKey`, `transcriptionModel` (see plan Interfaces) |
| `config/dev.example.json` | changed | add `OPENAI_BASE_URL`, `OPENAI_API_KEY` (empty placeholder), `TRANSCRIPTION_MODEL` |
| `lib/core/error/failure.dart` | changed | add `ClipNotFoundFailure`, `ClipTooLargeFailure`, `UnsupportedTranscriptionFormatFailure`. Do **not** reuse `UnsupportedClipFailure` / `ClipExceedsLimitFailure`: their messages promise MOV/M4V and 200 MB, which is wrong here |
| `lib/core/error/failure_message.dart` | changed | three new cases in the exhaustive switch |
| `lib/core/network/dio_client.dart` | new | `buildDio(AppConfig)`; template timeouts; **no** token interceptor (key is per-request in `TranscriptionApi`) |
| `lib/core/network/dio_error_mapper.dart` | new | template mapper (generic, no OpenAI specifics) |
| `lib/core/cancellation/cancellation_signal.dart` | new | pure-Dart cancel handle (no dio) used by Cubit → repository |
| `lib/app/di.dart` | changed | register `Dio`, `TranscriptionApi`, `TranscriptionRepository`, `TranscriptCubit` (`registerFactoryParam`) |
| `lib/app/app_routes.dart` | changed | replace `clipNext`/`clipNextSegment` with `clipTranscript = '/clip/transcript'` / `clipTranscriptSegment = 'clip/transcript'` |
| `lib/app/router.dart` | changed | sub-route `clip/transcript` → `TranscriptPage(clipPath: ...)`, mapping `extra` (`ImportedClip` → `.path`, `String` → itself, else null) |
| `lib/features/clip_import/presentation/pages/clip_import_page.dart` | changed | `_handleConfirmed` pushes `AppRoutes.clipTranscript` (still `extra: state.clip`) |
| `lib/core/widgets/coming_soon_page.dart` | deleted | placeholder that ADR-0002 §6 says TASK-002 deletes |
| `lib/l10n/arb/app_en.arb`, `app_vi.arb` | changed | add transcript + 3 error keys; remove `comingSoonTitle`/`comingSoonMessage` |
| `lib/core/README.md` | changed (verify) | mentions `ComingSoonPage`; update the reference |
| `lib/features/transcription/domain/entities/transcript.dart` | new | entity |
| `lib/features/transcription/domain/repositories/transcription_repository.dart` | new | interface |
| `lib/features/transcription/data/datasources/transcription_api.dart` | new | Dio multipart upload to OpenAI |
| `lib/features/transcription/data/models/transcription_response_dto.dart` | new | json_serializable DTO + `toEntity()` |
| `lib/features/transcription/data/repositories/transcription_repository_impl.dart` | new | pre-checks, `_guard`, OpenAI status pre-mapping |
| `lib/features/transcription/presentation/cubit/transcript_cubit.dart` + `transcript_state.dart` | new | Cubit + State |
| `lib/features/transcription/presentation/pages/transcript_page.dart` | new | Page + View |
| `lib/features/transcription/presentation/widgets/transcript_text_view.dart`, `transcript_loading_view.dart` | new | UI pieces |
| `lib/core/widgets/error_view.dart`, `empty_view.dart` | reused | `ErrorView(message:, onRetry:)`, `EmptyView(message:)` |
| `android/app/src/main/AndroidManifest.xml` | changed | add `<uses-permission android:name="android.permission.INTERNET"/>` |
| `test/app/router_test.dart`, `test/features/clip_import/presentation/pages/clip_import_flow_test.dart` | changed (minimal) | they reference `AppRoutes.clipNext` / `ComingSoonPage`; update references only so the existing suite compiles (A13) |
| `docs/adr/0003-transcription-api-integration.md` | new | provider, key location (dev-only, proxy before release), limits, timeouts, cancellation |

Patterns to copy: `lib/features/clip_import/**` (repository with injected I/O functions, Cubit guards, Page/View split, `ErrorView` usage), `.claude/skills/app-architecture/core-templates.md` (dio client, error mapper), `.claude/skills/api-integration/data-templates.md` (DTO, API, repository `_guard`). Package name `cliplingo`.

## API contract
Provider: **OpenAI Audio Transcriptions** (Q1 resolved). Synchronous: one request returns the full transcript.

- **Endpoint:** `POST {OPENAI_BASE_URL}/audio/transcriptions` (default base `https://api.openai.com/v1`)
- **Headers:** `Authorization: Bearer {OPENAI_API_KEY}`; `Content-Type: multipart/form-data` (set by Dio for `FormData`)
- **Request fields (multipart):**
  - `file` — the clip binary, `MultipartFile.fromFile(path, filename: basename(path))`. OpenAI uses the filename extension to detect the format.
  - `model` — `AppConfig.transcriptionModel` (default `gpt-4o-transcribe`)
  - `language` — `zh` (A12) [default]
  - `response_format` — omitted (default `json`)
- **Response 200:** `{"text": "...", "usage": {...}}` (`usage` is present for `gpt-4o-*` models and ignored). Only `text` is read.
- **Error body:** `{"error": {"message": String, "type": String, "param": String?, "code": String?}}`. Never shown to the user. Never logged in full.
- **Status mapping:**

| HTTP | Failure | Where mapped |
|---|---|---|
| 401 | `UnauthorizedFailure` (invalid/missing key) | core mapper |
| 403 | `ForbiddenFailure` | core mapper |
| 404 | `NotFoundFailure` (bad model / path) | core mapper |
| 413 | `ClipTooLargeFailure` | repository pre-map |
| 415 | `UnsupportedTranscriptionFormatFailure` | repository pre-map |
| 400 with `error.message` containing `file format` (case-insensitive) | `UnsupportedTranscriptionFormatFailure` | repository pre-map |
| other 400 / 422 | `ValidationFailure` | core mapper |
| 429 | `ServerFailure(statusCode: 429, code: error.code)` | core mapper (default branch) + repository fills `code` if cheap; generic message |
| 5xx | `ServerFailure(statusCode: ...)` | core mapper |
| timeouts / connection error / cancel / unknown | `TimeoutFailure` / `NetworkFailure` / `UnknownFailure` | core mapper |

- **Provider limits (OpenAI docs, checked 2026-12-05):** max upload **25 MB**; accepted types `flac, mp3, mp4, mpeg, mpga, m4a, ogg, wav, webm`. Of TASK-001's `{mp4, mov, m4v}`, only `mp4` is accepted.

App-side (domain) contract:
- Input: absolute local path of one clip file.
- Output: `Transcript { text: String }`.
- Errors mapped to `Failure`: table above + `ClipNotFoundFailure` (pre-check).

## Design
No design provided. Simple Material 3 layout: app bar "Transcript" with back, body = loading (spinner + "Transcribing…") / transcript text in a scrollable padded area using `textTheme.bodyLarge` / `EmptyView` / `ErrorView` with "Try again".

## Assumptions
- A1: Input to the screen is a local file path. `ClipImportView` keeps pushing `extra: ImportedClip`; `router.dart` (app layer) converts it to `clip.path`, so `features/transcription` never imports `features/clip_import`. A `String` extra is also accepted.
- A2: **[default, was Q6]** Transcription starts automatically when the page opens (`BlocProvider(create: ... ..transcribe())`). No "Start" button. Each visit costs one API call.
- A3: The API is synchronous (confirmed by Q1).
- A4: Only the `text` field is used. The `language` field from the earlier draft is dropped from the entity because the JSON response for `gpt-4o-transcribe` does not return it.
- A5: No user auth. Only the OpenAI key header, added per request in `TranscriptionApi`.
- A6: Per-request timeouts for transcription: `sendTimeout` 120 s, `receiveTimeout` 180 s, named constants in `transcription_api.dart`. Global Dio defaults stay at connect 15 s / receive 20 s.
- A7: **[default, was Q8]** Client-side size limit `kMaxTranscriptionFileBytes = 25 * 1000 * 1000` (decimal, conservative vs OpenAI's "25 MB"). Over the limit → `ClipTooLargeFailure`, no upload. Server 413 maps to the same failure. Note: TASK-001 still allows clips up to 200 MB, so many valid imports will hit this; see Q12.
- A8: Retrying is user-initiated only ("Try again"). No automatic retry: the request is a costly upload.
- A9: **[default, was Q9]** The transcript is a plain `Text` inside a scroll view (not selectable).
- A10: Cancelling (leaving the screen) yields `Err(UnknownFailure)` from the repository, but the Cubit is already closed and never emits it.
- A11: **[default, was Q4]** Provider-compatible extensions: `{'mp4'}` (case-insensitive), the intersection of TASK-001's formats and OpenAI's list. `.mov`/`.m4v` are rejected client-side with `UnsupportedTranscriptionFormatFailure`. No audio extraction or renaming tricks.
- A12: **[default, was Q5]** Source language is fixed to Mandarin; `language=zh` is sent with every request.
- A13: Existing tests that reference `AppRoutes.clipNext` or `ComingSoonPage` get only the minimal reference updates needed to compile and pass. No new test cases are written in this task.
- A14: **[default, was Q7]** Loading is an indeterminate spinner + "Transcribing…". No upload progress.
- A15: **[default, was Q10]** No privacy notice or consent screen: the key is dev-only and the app is not released. Revisit together with the backend proxy.
- A16: **[default, was Q11]** Draft en + vi copy is written by ui-developer. `UnauthorizedFailure` keeps its existing message ("Your session has expired…"), which is imprecise for a bad API key but acceptable for a dev-only build.

## Resolved questions
- [x] **Q1 (provider):** OpenAI Audio Transcriptions, `POST /v1/audio/transcriptions`, multipart `file` + `model`, JSON `{"text": ...}`, OpenAI error body and status codes. See API contract.
- [x] **Q2 (API key):** dev-only key via `config/dev.json` / `--dart-define-from-file`. ADR 0003 records that a backend proxy is required before any public release. No proxy work in this task.
- [x] **Q3 (merge order):** TASK-001 merged to `main`; this branch is rebased onto it. The former plan item 0 (shared foundations) is removed.
- [x] Q4–Q11: defaults chosen (A2, A7, A9, A11, A12, A14, A15, A16). The user can override any of them.

## Open questions (non-blocking)
- [ ] Q12: OpenAI's 25 MB limit is far below TASK-001's 200 MB import limit, and `.mov`/`.m4v` imports cannot be transcribed. Should TASK-001's limits/formats be tightened, or should a follow-up task add audio extraction/compression? (owner: product / principal developer)
- [ ] Q13: OpenAI's docs (checked 2026-12-05) mark `gpt-4o-transcribe`, `gpt-4o-mini-transcribe` and `whisper-1` as deprecated, with shutdown on **2027-02-26**, and recommend `gpt-transcribe`. That model takes `languages` (a list) instead of `language`. This task uses `gpt-4o-transcribe` as instructed, and the model is configurable via `TRANSCRIPTION_MODEL`. Should we switch to `gpt-transcribe` now (the API then sends `languages[]=zh` instead of `language=zh`) or in a follow-up before the shutdown? (owner: principal developer)
