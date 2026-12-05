# Review — feature/TASK-002-transcribe-transcript
Round: 1

**Scope:** 18 tracked files changed (+345/−120, incl. `pubspec.lock` +144) plus 15 new files (`lib/core/cancellation/`, `lib/core/network/`, `lib/features/transcription/**`, ADR 0003, task docs). Base: `main`. All work is uncommitted on the branch.
**Checks:** format ✅ (0 changed) · analyze ✅ (No issues found) · tests ✅ (101 passed, 0 failed; existing suite only)
**Tests:** No new tests, by explicit user decision for this task (spec "Out of scope", A13). Not flagged.
**Acceptance criteria (verified by reading the code; no runtime/device check):**
AC1 ✅ · AC2 ✅ · AC3 ✅ · AC4 ✅ · AC5 ✅ · AC6 ✅ · AC7 ✅ · AC8 ✅ · AC9 ✅ · AC10 ✅ · AC11 ✅ · AC12 ✅ (copy is "session expired", accepted by A16) · AC13 ✅ · AC14 ✅ · AC15 ✅ · AC16 ✅

Security / privacy summary:
- The key is read only from `--dart-define` (`AppConfig.openAiApiKey`, default `''`). `config/*.json` and `*.g.dart` are git-ignored (checked with `git check-ignore`). `config/dev.example.json` has an empty key.
- `Authorization` is set per request in `TranscriptionApi` (`Options.headers`), not on the shared `Dio` `BaseOptions`. `_apiKey` is not referenced anywhere else.
- `LogInterceptor` is debug-only, with `requestHeader: false` and `responseHeader: false`. Bodies are off by the dio 5.11.1 defaults (checked in `interceptors/log.dart`). The error path prints only the URI and `DioException.toString()`, with no body.
- The repository logs only `e.runtimeType` plus a stack trace. It never logs the path, body, transcript or key (AC13, NFR5).
- ADR 0003 §2 states that a backend proxy is required before any public release (NFR2).

## Findings

### [MINOR] The pre-checks run outside `_guard`, so the repository can throw and the screen can get stuck on the spinner
**Where:** lib/features/transcription/data/repositories/transcription_repository_impl.dart:L49-L60 (default I/O at L40-L42)
**Problem:** `_fileExists(clipPath)` and `_fileSize(clipPath)` (`File.existsSync()` / `File.lengthSync()`) run before `_guard`. `lengthSync()` throws `FileSystemException` if the file is removed or becomes unreadable between the two calls (for example, the OS purges the picker cache). `existsSync()` can also throw for odd paths. In those cases `transcribe()` throws, which breaks the interface contract "Never throws".
**Why it matters:** `TranscriptCubit.transcribe()` (transcript_cubit.dart:L50) has no try/catch, and the page calls it with `unawaited`. The cubit has already emitted `loading`. It never leaves that state, the error goes to the zone as an uncaught async error, and the `loading` re-entry guard blocks every later `transcribe()`. The user sees an endless spinner with no "Try again". The chance is low (a TOCTOU window), but the result is a dead screen.
**Fix:** Move the file pre-checks inside a try that maps file-system errors to a failure. For example:
```dart
final bool exists;
final int size;
try {
  exists = _fileExists(clipPath);
  if (!exists) return const Err(ClipNotFoundFailure());
  if (!kTranscriptionExtensions.contains(_extensionOf(clipPath))) {
    return const Err(UnsupportedTranscriptionFormatFailure());
  }
  size = _fileSize(clipPath);
} on FileSystemException {
  return const Err(ClipNotFoundFailure());
}
if (size > kMaxTranscriptionFileBytes) return const Err(ClipTooLargeFailure());
```
Owner: api-developer.

### [MINOR] The no-body logging rule depends on dio defaults instead of explicit flags
**Where:** lib/core/network/dio_client.dart:L23-L29
**Problem:** Plan item 1 asks for `requestBody: false, responseBody: false, requestHeader: false, responseHeader: false`. The code sets only the two header flags. The comment says "keep them off", but nothing in the code keeps them off: the bodies stay hidden only because dio 5.11.1 defaults them to `false`.
**Why it matters:** NFR5 is a privacy requirement. The response body holds the transcript, and the request body holds the clip. A future dio default change, or someone copying this block and flipping one flag, would silently start logging them. Explicit flags turn the rule into code that can be checked in review.
**Fix:** Add `requestBody: false, responseBody: false,` to the `LogInterceptor(...)` call. If very_good_analysis reports `avoid_redundant_argument_values`, add a line-level `// ignore:` with the NFR5 reason.
Owner: architect.

### [MINOR] An empty `OPENAI_API_KEY` still uploads the full clip before getting a 401
**Where:** lib/features/transcription/data/datasources/transcription_api.dart:L44-L59 (key default in lib/core/config/app_config.dart:L8)
**Problem:** If `config/dev.json` lacks `OPENAI_API_KEY` (the default is `''`), every attempt streams up to 25 MB with `Authorization: Bearer ` and only then fails with 401. That 401 shows as "Your session has expired".
**Why it matters:** This is the most likely misconfiguration for a new developer. It wastes bandwidth on every retry, and the message points away from the real cause. AC12 still passes, so this is not a blocker.
**Fix:** In `TranscriptionRepositoryImpl.transcribe`, after the file pre-checks, return `const Err(UnauthorizedFailure())` with no network call when the key is blank. Expose it, for example, as `bool get hasApiKey => _apiKey.isNotEmpty;` on `TranscriptionApi`. Also log one `_logger.w('OPENAI_API_KEY is not configured')`, which logs no value.
Owner: api-developer.

### [NIT] The 429 `ServerFailure.code` is not filled in
**Where:** lib/features/transcription/data/repositories/transcription_repository_impl.dart:L86-L97
**Problem:** The spec status table says the repository "fills `code` if cheap" for 429. The code falls through to `mapDioException`, which returns `ServerFailure(statusCode: 429)` with no `code`. The user-facing behaviour (a generic message) is correct.
**Fix (optional):** Add `case 429:` that returns `Err(ServerFailure(statusCode: 429, code: _errorCode(response.data)))`. It can reuse the map-walking logic in `_mentionsFileFormat`.

### [NIT] `_buildBody` helper method in `TranscriptView`
**Where:** lib/features/transcription/presentation/pages/transcript_page.dart:L48-L73
**Problem:** The conventions prefer widget classes over `Widget _buildX()` helpers. Here it is a `BlocBuilder` builder tear-off, so the cost is small.
**Fix (optional):** Inline it as `builder: (context, state) => switch (...)`, or extract a private `_TranscriptBody` widget that reads the state.

## Good things
- Cancellation is clean and keeps the layers separate. The pure-Dart `CancellationSignal` keeps `dio` out of the Cubit. `close()` cancels before `super.close()`, the `isClosed` check follows the only `await`, and an already-cancelled signal short-circuits before any upload (AC14, NFR3).
- The data layer follows the contract closely. OpenAI-specific 413/415/400-"file format" are pre-mapped in the repository and the generic mapper stays generic. A non-map body and a missing `text` both become `FormatException` and then `UnknownFailure` without logging the body. The file is streamed with `MultipartFile.fromFile` (NFR1), and per-request timeouts are named constants (A6).
- Routing keeps `features/transcription` independent of `clip_import`: the `ImportedClip` → path mapping is done in `app/router.dart`. The `ComingSoonPage` removal also clears the last `core` → `features` import. Existing tests were updated only at the references, as A13 requires.

## Verdict: APPROVE WITH COMMENTS
There are no BLOCKER or MAJOR findings. The three MINOR items can be fixed before merge or tracked in a ticket. The first one (repository can throw from the pre-checks) is the most worth fixing now, because the result is a screen stuck on the spinner. The acceptance criteria were checked by reading the code only. The optional manual checks in plan.md "Verification" are still the only runtime proof, because this task has no tests.
