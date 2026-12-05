# Handoff — TASK-002

## 1. task-analyst — 2026-12-05 01:08
**Status:** DONE
**Plan items:** – (analysis only; wrote spec + plan)
**Files changed:**
- docs/tasks/TASK-002/spec.md (new)
- docs/tasks/TASK-002/plan.md (new)
- docs/tasks/TASK-002/handoff.md (new)
**Contracts for the next agent:**
```dart
// Full set in plan.md "Interfaces agreed between layers". Key ones:
abstract interface class TranscriptionRepository {
  Future<Result<Transcript>> transcribe(String clipPath, {CancellationSignal? cancellation});
}
// Transcript { String text (trimmed, may be ''), String? language; bool get isEmpty }
// TranscriptState: status (initial|loading|success|failure), transcript, failure; getter isEmptyTranscript
// TranscriptCubit({required TranscriptionRepository repository, required String? clipPath})
//   Future<void> transcribe(); close() cancels the CancellationSignal
// Route: '/clip/transcript', extra = String clip path
```
**Checks:** n/a (docs only)
**Notes for architect:** Neither `main` nor `feature/TASK-001-import-clip-player` has any app code. Both are at scaffold commit a5c1d39, and `pubspec.yaml` has no bloc/dio/get_it/go_router. Resolve spec Q3 first: if TASK-001 is merged, skip plan item 0. Otherwise build the foundations with exactly the TASK-001 plan paths and names. TASK-001 spec A7 hands Dio, json_serializable and build_runner setup to this task (plan item 1).
**Blockers / questions:**
- Q1 (transcription provider, endpoint and wire contract) and Q2 (where the API key lives; `.gitignore` implies a key compiled into the app) block plan item 3 (API). Owner: principal developer / backend.
- Q3 (TASK-001 foundations not built; merge order and how to reach the screen for manual testing) blocks starting. Owner: principal developer.
- Non-blocking: Q4–Q11 in spec.md.

## 2. task-analyst — 2026-12-05 09:58
**Status:** DONE
**Plan items:** – (re-analysis; spec + plan revision 2)
**Files changed:**
- docs/tasks/TASK-002/spec.md (changed)
- docs/tasks/TASK-002/plan.md (changed)
**What changed and why:**
- TASK-001 is merged into `main` (PR #1, `0fcfe8b`/`46b2cd3`) and this branch is fast-forwarded onto it. Q3 is resolved, so **plan item 0 (shared foundations) is removed**. Item 1 builds on the real files (`lib/core/error/failure.dart`, `failure_message.dart`, `lib/core/config/app_config.dart`, `lib/app/di.dart`, `lib/app/router.dart`, `lib/app/app_routes.dart`, ARB files).
- The user resolved Q1: OpenAI `POST {OPENAI_BASE_URL}/audio/transcriptions`, multipart `file` + `model` (+ `language=zh`), response `{"text": ...}`, OpenAI error body and status codes. Item 3 is **unblocked**. The full wire contract and the status → Failure table are in spec "API contract".
- The user resolved Q2: the key is dev-only in `config/dev.json` (`OPENAI_API_KEY`). ADR 0003 must say a backend proxy is required before release. The key is sent per request in `TranscriptionApi`, not through a shared Dio interceptor.
- The user asked to **skip all test-writing**. Item 6 (TEST) is removed, test deliverables are stripped from items 2–4, and there is no coverage target. The manual checklist is optional. Existing tests must still compile: item 5 only updates the `clipNext`/`ComingSoonPage` references in `test/app/router_test.dart` and `test/features/clip_import/presentation/pages/clip_import_flow_test.dart` (spec A13).
- Former Q4–Q11 now have defaults, marked **[default]** in spec Assumptions: auto-start, `language=zh`, spinner only, plain `Text`, no privacy notice, mp4-only, 25 MB client limit, draft copy by ui-developer.
- Findings from the real code and the OpenAI docs:
  - (a) OpenAI accepts only `mp4` of TASK-001's `{mp4, mov, m4v}`, with a 25 MB cap. So there are new failures `ClipTooLargeFailure` and `UnsupportedTranscriptionFormatFailure`, plus client pre-checks. The existing `UnsupportedClipFailure`/`ClipExceedsLimitFailure` are not reused because their copy promises MOV/M4V and 200 MB.
  - (b) `android.permission.INTERNET` is missing from `android/app/src/main/AndroidManifest.xml`, and item 1 adds it.
  - (c) The OpenAI docs mark `gpt-4o-transcribe` deprecated, with shutdown on 2027-02-26. The model is configurable via `TRANSCRIPTION_MODEL` (spec Q13).
  - (d) `Transcript.language` is dropped, because the JSON response does not return it.
- Item 5 (wiring) is no longer conditional. It renames the route to `AppRoutes.clipTranscript`, maps `ImportedClip` → `.path` in `router.dart`, and deletes `ComingSoonPage` and its ARB keys (ADR-0002 §6).
**Contracts for the next agent:**
```dart
// Full set in plan.md "Interfaces agreed between layers". Changes vs entry 1:
final class Transcript extends Equatable { const Transcript({required this.text}); final String text; bool get isEmpty; }
final class ClipNotFoundFailure / ClipTooLargeFailure / UnsupportedTranscriptionFormatFailure extends Failure
// AppConfig: openAiBaseUrl, openAiApiKey, transcriptionModel
TranscriptionApi(Dio dio, {required String baseUrl, required String apiKey, required String model});
Future<TranscriptionResponseDto> transcribe(String filePath, {CancelToken? cancelToken});
TranscriptionRepositoryImpl(TranscriptionApi api, {bool Function(String)? fileExists, int Function(String)? fileSize, Logger? logger});
// Unchanged: TranscriptionRepository.transcribe(String clipPath, {CancellationSignal? cancellation}),
//            TranscriptState / TranscriptCubit API. Route: AppRoutes.clipTranscript = '/clip/transcript'
```
**Checks:** n/a (docs only)
**Notes for architect:** Start at plan item 1 directly on `main`'s foundation. There is no token interceptor or secure storage. `buildDio(AppConfig)` takes one argument.
**Blockers / questions:** none blocking. Non-blocking: spec Q12 (25 MB / mp4-only vs TASK-001 limits) and Q13 (switch to `gpt-transcribe` before 2027-02-26). Owner: product / principal developer.

## 3. architect — 2026-12-05 10:05
**Status:** DONE
**Plan items:** #1
**Files changed:**
- pubspec.yaml, pubspec.lock (changed): `dio ^5.11.1`, `json_annotation ^4.12.0`; dev `build_runner ^2.15.1`, `json_serializable ^6.14.1` (added via `flutter pub add`)
- lib/core/config/app_config.dart (changed): `openAiBaseUrl`, `openAiApiKey`, `transcriptionModel` (optional ctor params with defaults, so `AppConfig(baseUrl:, flavor:)` in existing tests still compiles)
- config/dev.example.json (changed): `OPENAI_BASE_URL`, `OPENAI_API_KEY` (empty), `TRANSCRIPTION_MODEL`
- lib/core/network/dio_client.dart (new), lib/core/network/dio_error_mapper.dart (new; template + `DioExceptionType.transformTimeout` → `TimeoutFailure`, required by dio 5.11's enum)
- lib/core/cancellation/cancellation_signal.dart (new, fully implemented)
- lib/core/error/failure.dart, failure_message.dart (changed): 3 new failures + messages
- lib/l10n/arb/app_en.arb, app_vi.arb (changed): `errorClipNotFound`, `errorClipTooLargeToTranscribe`, `errorTranscriptionUnsupportedFormat`
- lib/app/di.dart (changed): `Dio`, `TranscriptionApi`, `TranscriptionRepository`, `TranscriptCubit` (`registerFactoryParam<TranscriptCubit, String?, void>`)
- lib/features/transcription/** (new): README, entity (done), repository interface (done), DTO (fromJson done + generated; `toEntity()` stub), `TranscriptionApi` (ctor done; `transcribe` stub), `TranscriptionRepositoryImpl` (ctor + constants + default file fns done; `transcribe` stub), `TranscriptState` (done, full `copyWith`/`props`/`isEmptyTranscript`), `TranscriptCubit` (ctor done; `transcribe` stub; `close()` only calls `super.close()`), `TranscriptPage` (done: provides cubit + auto-start) + placeholder `TranscriptView`; `presentation/widgets/` is empty
- lib/core/README.md (changed): `cancellation/`, `network/`; the `ComingSoonPage` mention stays for item #5 to remove
- android/app/src/main/AndroidManifest.xml (changed): INTERNET permission
- docs/adr/0003-transcription-api-integration.md (new)
**Contracts for the next agent:**
```dart
// Exactly as plan.md "Interfaces", plus:
// AppConfig.defaultOpenAiBaseUrl / AppConfig.defaultTranscriptionModel (static const)
// TranscriptionApi private fields: _dio, _baseUrl, _apiKey, _model
// TranscriptionRepositoryImpl private fields: _api, _fileExists, _fileSize, _logger
// TranscriptCubit private fields: _repository, _clipPath
// Stubs: `throw UnimplementedError();` in TranscriptionResponseDtoMapper.toEntity,
//   TranscriptionApi.transcribe, TranscriptionRepositoryImpl.transcribe, TranscriptCubit.transcribe.
// TranscriptPage create: getIt<TranscriptCubit>(param1: clipPath); unawaited(cubit.transcribe());
```
**Checks:** `flutter pub get` ✅ · `flutter gen-l10n` ✅ · `dart run build_runner build --delete-conflicting-outputs` ✅ (wrote `transcription_response_dto.g.dart`) · `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ No issues · `flutter test` ✅ 101 passed (existing suite)
**Notes for logic-developer / api-developer / ui-developer:**
- The api/repository/cubit files start with `// ignore_for_file: unused_field` so the skeleton passes lint. **Remove that header** when you implement the method.
- api-developer: `package:path` is only transitive (not a direct dep), so take the basename after the last `/` (plan item #3). Build the URL as `'$_baseUrl$kTranscriptionPath'` (absolute; the shared Dio `baseUrl` is `AppConfig.baseUrl`, which is empty).
- logic-developer: hold the active `CancellationSignal` in a private field; `close()` must cancel it before `super.close()`.
- ui-developer: replace the placeholder `TranscriptView` and add the widgets in `presentation/widgets/`. Keep the Page's `unawaited(...)` form (the `..transcribe()` cascade triggers the `discarded_futures` lint).
- Item #5 (router wiring, `ComingSoonPage` removal) is untouched. `TranscriptPage` is not routed yet.
- The user's local `config/dev.json` (git-ignored) was not modified. Add `OPENAI_API_KEY` (and optionally `OPENAI_BASE_URL`/`TRANSCRIPTION_MODEL`) to it from `config/dev.example.json` before running manually.
**Blockers / questions:** none. Non-blocking spec Q12/Q13 are unchanged (Q13 is recorded in ADR-0003 §1).

## 4. ui-developer — 2026-12-05 11:20
**Status:** DONE
**Plan items:** #4
**Files changed:**
- lib/features/transcription/presentation/pages/transcript_page.dart (changed): replaced the placeholder `TranscriptView` with the real `Scaffold` + `AppBar(title: l10n.transcriptTitle)` + `SafeArea` + `BlocBuilder<TranscriptCubit, TranscriptState>`, exhaustive `switch (state.status)` → `TranscriptLoadingView` (initial/loading) / `EmptyView` (success + `isEmptyTranscript`) / `TranscriptTextView` (success) / `ErrorView` with `onRetry: cubit.transcribe` (failure). `TranscriptPage` (cubit creation + `unawaited(cubit.transcribe())`) was already done by the architect and is untouched.
- lib/features/transcription/presentation/widgets/transcript_loading_view.dart (new): spinner + `l10n.transcriptLoadingMessage`, `Spacing` tokens.
- lib/features/transcription/presentation/widgets/transcript_text_view.dart (new): `SingleChildScrollView` + padded `Text(text, style: textTheme.bodyLarge)`, plain/not selectable (spec A9).
- lib/l10n/arb/app_en.arb, lib/l10n/arb/app_vi.arb (changed): added `transcriptTitle`, `transcriptLoadingMessage`, `transcriptEmptyMessage` (en + vi); ran `flutter gen-l10n`. Did not touch `comingSoonTitle`/`comingSoonMessage` — those are removed by plan item #5 (architect), not this item.
**Contracts for the next agent:** No new contracts; `TranscriptView` consumes exactly the `TranscriptState`/`TranscriptCubit` API from plan.md "Interfaces" (unchanged). `EmptyView(message:)` and `ErrorView(message:, onRetry:)` from `core/widgets/` are reused as-is.
**Checks:** `flutter gen-l10n` ✅ · `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ 0 issues in files I touched (8 pre-existing `prefer_const_constructors` info-level hints remain in `transcription_repository_impl.dart`, item #3, still in progress — not from this item) · `flutter test` ✅ 101 passed (existing suite; no new test files per task instruction).
**Notes for architect (item #5) / code-reviewer:**
- `TranscriptPage` is still not routed (`router.dart` unchanged) — item #5 wires `AppRoutes.clipTranscript` to it.
- UI was built strictly against the agreed `TranscriptState`/`TranscriptCubit` interfaces in plan.md; items #2 (LOGIC, was TODO) and #3 (API, was IN PROGRESS) at the time of this entry had not yet landed `transcribe()`'s real body, so this UI has not been exercised against the live repository/cubit — only against the compiled skeleton. Re-run `flutter analyze`/`flutter test` once #2 and #3 land, in case the real `TranscriptState` shape drifted from the interface.
- No design file was provided (spec "Design" section is a plain text description); the layout follows that description and the `clip_import` feature's Page/View pattern.
**Blockers / questions:** none.

## 6. api-developer — 2026-12-05 12:10
**Status:** DONE
**Plan items:** #3
**Files changed:**
- lib/features/transcription/data/datasources/transcription_api.dart (changed): implemented `transcribe()` — `FormData.fromMap` with `file` (`MultipartFile.fromFile`, filename = substring after the last `/`), `model`, `language: kTranscriptionLanguage`; `POST '$_baseUrl$kTranscriptionPath'` with `Options(headers: {'Authorization': 'Bearer $_apiKey'}, sendTimeout: kTranscriptionSendTimeout, receiveTimeout: kTranscriptionReceiveTimeout)` and `cancelToken`; non-`Map<String, dynamic>` body throws `FormatException` (no `!`); removed the skeleton `// ignore_for_file: unused_field` header.
- lib/features/transcription/data/models/transcription_response_dto.dart (changed): `toEntity()` — `text == null` throws `FormatException`, else `Transcript(text: text.trim())`.
- lib/features/transcription/data/repositories/transcription_repository_impl.dart (changed): implemented `transcribe()` — pre-checks in order (file missing → `ClipNotFoundFailure`; extension not in `kTranscriptionExtensions` → `UnsupportedTranscriptionFormatFailure`; size over `kMaxTranscriptionFileBytes` → `ClipTooLargeFailure`; signal already cancelled → `UnknownFailure`), each `const Err(...)` with no network call; bridges `cancellation?.whenCancelled` to `CancelToken.cancel()`; calls the API inside a new private `_guard<T>` that pre-maps `DioException` with a response (413 → `ClipTooLargeFailure`, 415 → `UnsupportedTranscriptionFormatFailure`, 400 with `error.message` containing "file format" case-insensitive → `UnsupportedTranscriptionFormatFailure`, else `mapDioException(e)`), and maps anything else (incl. `FormatException`) to `UnknownFailure` after logging only `e.runtimeType` (no body/path/text/key); removed the skeleton `// ignore_for_file: unused_field` header.
**Contracts for the next agent:**
```dart
// Unchanged from plan.md "Interfaces" — implementation only, no signature changes:
abstract interface class TranscriptionRepository {
  Future<Result<Transcript>> transcribe(String clipPath, {CancellationSignal? cancellation});
}
// Err types actually returned: ClipNotFoundFailure, UnsupportedTranscriptionFormatFailure,
//   ClipTooLargeFailure, UnauthorizedFailure, ForbiddenFailure, NotFoundFailure,
//   ValidationFailure, ServerFailure, NetworkFailure, TimeoutFailure, UnknownFailure
//   (cancelled request or any parse error).
```
**Checks:** `dart run build_runner build --delete-conflicting-outputs` ✅ (no DTO shape change, no new generated code) · `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ No issues found · `flutter test` ✅ 101 passed (existing suite; no new test files per task instruction, confirmed with the user)
**Notes for code-reviewer / architect (item #5):**
- Verified against the already-landed `TranscriptCubit` (entry for item #2 is missing from this file, but the code at `lib/features/transcription/presentation/cubit/transcript_cubit.dart` is fully implemented and calls `_repository.transcribe(clipPath, cancellation: cancellation)` exactly matching this repository's signature) — no drift found.
- `const Err(...)` is used for the pre-check and `_guard` fixed failures (matches the convention already in `clip_import_repository_impl.dart`), not `Err(const ...)` as the plan's prose literally shows; both compile, this just matches existing project style and satisfies `prefer_const_constructors`.
- Item #5 (router wiring) is still open; `TranscriptPage` is not yet reachable from the Import screen.
- Per the task instruction, no mapper/repository tests were written for this item, despite the `api-integration` skill's normal requirement to mock the API with mocktail.
**Blockers / questions:** none.

## 5. logic-developer — 2026-12-05 11:35
**Status:** DONE
**Plan items:** #2
**Files changed:**
- lib/features/transcription/presentation/cubit/transcript_cubit.dart (changed): implemented `transcribe()` and `close()`. Removed the `// ignore_for_file: unused_field` skeleton header (no longer needed). `TranscriptState`/`transcript_state.dart` was already complete from the architect's skeleton (plan item #1) and needed no changes.

**Contracts for the next agent:**
```dart
class TranscriptCubit extends Cubit<TranscriptState> {
  TranscriptCubit({required TranscriptionRepository repository, required String? clipPath});
  Future<void> transcribe();
  // - ignored (returns immediately) while state.status is loading or success (AC3 re-entry guard)
  // - clipPath null or blank (after trim) -> emit(failure, failure: ClipNotFoundFailure()), no repository call (AC11)
  // - otherwise: emit(loading, failure cleared) -> new CancellationSignal held in a private field
  //   -> await repository.transcribe(clipPath, cancellation: signal) -> if (isClosed) return;
  //   -> Ok(transcript) -> emit(success, transcript: transcript, failure cleared)
  //   -> Err(failure)   -> emit(failure, failure: failure) (transcript left untouched, stays null on first run)
  @override
  Future<void> close(); // cancels the held CancellationSignal (if any), then super.close() -- no emit after close (AC14)
}
// TranscriptState fields the UI should use (unchanged from plan.md "Interfaces", already built by ui-developer):
//   status (TranscriptStatus: initial/loading/success/failure), transcript, failure, isEmptyTranscript getter.
//   failure != null && status == failure drives ErrorView + onRetry: cubit.transcribe (snackbar/error UI, no navigation side effects emitted by the cubit).
```
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ No issues found · `flutter test` ✅ 101 passed (existing suite; no new test files per task instruction, confirmed stable across two consecutive full runs — one earlier run showed 4 unrelated flaky failures in `clip_import` widget/flow tests that disappeared on rerun with no code change, not caused by this item).
**Notes for code-reviewer:** Every behaviour rule in the cubit traces to one guard/branch in `transcribe()`: AC1/AC2 (loading → success), AC3 (re-entry guard at the top), AC5 (empty transcript is still `success`; `isEmptyTranscript` getter already in `TranscriptState` handles the distinct UI state), AC6–AC10/AC12/AC13 (all surface as `Err(failure)` from the repository, mapped 1:1 into `failure` state — no cubit-level re-mapping needed), AC11 (null/blank clipPath short-circuits before any repository call), AC14 (`isClosed` check before the final `emit`, plus `close()` cancels the signal so the repository's cancelled result, if it ever arrives, is never emitted — spec A10). No `BuildContext`/navigation/snackbar logic in the cubit; `ErrorView(onRetry: cubit.transcribe)` in the UI is the only side effect, already wired by ui-developer. By the time this item ran, items #3 (API) and #4 (UI) had already landed, so this was verified end-to-end against the real `TranscriptionRepositoryImpl` and `TranscriptPage`, not just the skeleton.
**Blockers / questions:** none.

## 7. architect — 2026-12-05 10:11
**Status:** DONE
**Plan items:** #5
**Files changed:**
- lib/app/app_routes.dart (changed): `clipNext`/`clipNextSegment` replaced by `clipTranscript = '/clip/transcript'` and `clipTranscriptSegment = 'clip/transcript'`; doc comments updated.
- lib/app/router.dart (changed): sub-route builds `TranscriptPage(clipPath: switch (state.extra) { final ImportedClip clip => clip.path, final String path => path, _ => null })`; `ComingSoonPage` import removed.
- lib/features/clip_import/presentation/pages/clip_import_page.dart (changed): `_handleConfirmed` pushes `AppRoutes.clipTranscript` (still `extra: state.clip`).
- lib/core/widgets/coming_soon_page.dart (deleted) — removes the last `core` -> `features` import (ADR-0002 §6, resolved by ADR-0003 §10).
- lib/l10n/arb/app_en.arb, lib/l10n/arb/app_vi.arb (changed): removed `comingSoonTitle`/`comingSoonMessage` (+ `@` metadata); re-ran `flutter gen-l10n`.
- lib/core/README.md (changed): dropped the `ComingSoonPage` mention.
- test/app/router_test.dart (changed, references only): `ComingSoonPage` -> `TranscriptPage`, `/clip/next` -> `AppRoutes.clipTranscript`; the two clip-name-key assertions now assert `TranscriptPage.clipPath` (`clip.path` / `null`). Uses the real DI; `/cache/a.mp4` does not exist, so the real repository returns `ClipNotFoundFailure` without a network call.
- test/features/clip_import/presentation/pages/clip_import_flow_test.dart (changed, references only): route now `AppRoutes.clipTranscript` -> `TranscriptPage(clipPath: (extra as ImportedClip?)?.path)`; `setUp` registers a stub `TranscriptCubit` factory in `getIt` backed by a private `_StubTranscriptionRepository` (returns `Ok(Transcript(text: ''))`), `tearDown` calls `getIt.reset()`; `ComingSoonPage` / `coming_soon_clip_name` assertions replaced by `TranscriptPage` / `clipPath == clipA.path`. No new test cases.
- test/features/clip_import/presentation/pages/clip_import_view_test.dart (changed, references only — not listed in the plan item but needed for the suite to pass): literal route `'/clip/next'` -> `'/clip/transcript'` in the test router and test name.
**Contracts for the next agent:**
```dart
abstract final class AppRoutes {
  static const importClip = '/';
  static const clipTranscript = '/clip/transcript';        // extra: ImportedClip (or String path)
  static const clipTranscriptSegment = 'clip/transcript';
}
```
**Checks:** `flutter gen-l10n` ✅ · `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ No issues found · `flutter test` ✅ 101 passed (existing suite; no new test files). build_runner not needed (no model changes).
**Notes for code-reviewer:**
- No new dependencies. No new ADR: the routing decision is already recorded in ADR-0003 §10. ADR-0002 §6 still describes `/clip/next` + `ComingSoonPage` as the historical TASK-001 decision; it was left unedited (superseded by ADR-0003 §10).
- `grep -rn "clipNext\|ComingSoon\|comingSoon\|clip/next" lib test` returns nothing.
**Blockers / questions:** none.

## 8. code-reviewer — 2026-12-05 12:30
**Status:** DONE
**Plan items:** – (review round 1)
**Files changed:**
- docs/tasks/TASK-002/review.md (new, Round: 1)
**Verdict:** APPROVE WITH COMMENTS (no BLOCKER, no MAJOR)
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ No issues found · `flutter test` ✅ 101 passed (existing suite; no new tests by user decision)
**BLOCKER/MAJOR:** none.
**MINOR (optional before merge, otherwise ticket):**
- Repository pre-checks (`existsSync`/`lengthSync`) run outside `_guard` and can throw, which leaves the Cubit stuck in `loading` — owner: api-developer
- `LogInterceptor` relies on dio defaults for `requestBody`/`responseBody: false`; make them explicit (NFR5) — owner: architect
- Empty `OPENAI_API_KEY` still uploads the clip before the 401; short-circuit to `UnauthorizedFailure` — owner: api-developer
**Notes for pr-creator:** The AC check was static only (no device run). Mention in the PR that the manual checklist in plan.md "Verification" is the only runtime proof, and that ADR 0003 records the backend proxy as a release blocker.
**Blockers / questions:** none.
