# Plan — TASK-006

> Revision 2 (2026-12-05). The user resolved Q1, Q8, Q9 and Q11 (see the spec, Revision 2). Changes from revision 1:
> - **Q1, FFmpeg:**
>   - Native items #3 (Android) and #4 (iOS) are replaced. Item #3 is now a Dart-only `AudioExtractor` built on **`ffmpeg_kit_flutter_new_audio` `^3.0.0`** (LGPL-3.0, no GPL components). It was checked on pub.dev on 2026-12-05: v3.0.0 was published about 2 weeks earlier, the publisher is verified, and the package is not discontinued.
>   - Item #4 is **dropped**; its number is kept unused.
>   - Item #1 now also adds the FFmpeg package, bumps iOS 14.0 → **15.0**, checks Android `minSdk` ≥ 24, and writes ADR-0007 with the size, LGPL and minimum-version consequences.
> - **Q8:** item #13 makes `FixedAspectVideoFrame`'s letterbox/pillarbox backdrop **fully transparent**. The control bar's glass outline is not touched.
> - **Q9:** item #13 adds a 12 dp margin around the **whole control bar**, measured from the screen edges.
> - **Q11, no new automated tests:**
>   - New-test items #15 and #16 are **dropped**; their numbers are kept unused.
>   - Item #14 keeps only reference fixes for existing tests.
>   - Item #17 is **manual verification, not an automated-test task**.
> - Still open with their defaults: Q2 (blocks the entity shape in item 7 and the layout in item 12, default A8), Q3–Q7, Q10, Q12.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Foundations: ADRs, packages, platform minimums, DB skeleton, routes.**<br>**ADR-0007** `docs/adr/0007-audio-extraction-before-transcription.md` covers:<br>• the root cause (spec A-1);<br>• the decision: `ffmpeg_kit_flutter_new_audio` `^3.0.0`, with the verification date, version and publisher; the original `ffmpeg_kit_flutter` is discontinued;<br>• the stream-copy and re-encode commands, plus the FR4 fallback;<br>• the rejected options: chunking (A-3) and the native platform channel (user decision);<br>• **size:** the APK/IPA delta. Record it from `flutter build apk --analyze-size` before and after the dependency, and from an iOS archive if one is available; otherwise item 17 fills it in;<br>• **LGPL obligations:** only the LGPL variant (no `*_gpl`, full or `ffmpeg_kit_flutter_new`); FFmpeg must be linked dynamically (Android `.so`; confirm the iOS xcframeworks are dynamic frameworks, risk R13); license notices on the licenses page; an LGPL source/offer note;<br>• **platform minimums:** iOS 14.0 → 15.0 (iOS 14 devices lose updates) and Android API 24;<br>• a risk of its own: this is a single-maintainer fork. Exit plan: swap in a native channel behind `AudioExtractor`.<br>**ADR-0008** `docs/adr/0008-local-lesson-persistence.md` covers:<br>• `drift` vs `sqflite` / `hive_ce` (`isar` is unmaintained);<br>• schema v1, the fingerprint key (Q4), relative video paths and the video copy policy (Q7);<br>• feature isolation through `lib/core/database/`.<br>**Packages:** add `ffmpeg_kit_flutter_new_audio: ^3.0.0`, `drift`, `drift_flutter`, `path_provider` and `crypto`, plus dev `drift_dev`. Then run `flutter pub get` and `build_runner`.<br>**Platform:**<br>• `ios/Podfile`: `platform :ios, '15.0'`.<br>• `project.pbxproj`: every `IPHONEOS_DEPLOYMENT_TARGET = 15.0`.<br>• Check the effective Android `minSdk`; set `minSdk = 24` in `android/app/build.gradle.kts` if `flutter.minSdkVersion` is lower.<br>• Run `pod install`, then `flutter build apk --debug` and an iOS build.<br>**Licenses:** check whether the FFmpeg notices already appear on `showLicensePage`. If not, register them with `LicenseRegistry.addLicense` in `bootstrap.dart` (an asset under `assets/licenses/`).<br>**DB:** `lib/core/database/app_database.dart` + `tables.dart` with `SavedClips`, `LessonLines` and `VocabEntries` (spec "Local data contract"):<br>• `schemaVersion = 1`;<br>• `PRAGMA foreign_keys = ON` in `beforeOpen`;<br>• **lazy open** (risk R5);<br>• an `AppDatabase.forTesting(QueryExecutor)` constructor.<br>Then run `drift_dev schema dump` for v1.<br>**Failures:** add `SavedLessonNotFoundFailure` and `LocalStorageFailure` to `failure.dart` and `failure_message.dart`, with ARB keys `errorSavedLessonNotFound` and `errorLocalStorage` (en + vi).<br>**Source type:** `lib/features/lesson/domain/entities/lesson_source.dart` (sealed `LessonSource`).<br>**Routes:**<br>• `AppRoutes.savedLesson = '/lesson/:id'` + `savedLessonPath(int id)`.<br>• `router.dart`: a top-level route → `LessonPage(source: SavedLessonSource(id))`; `/clip/lesson` maps `extra` → `ImportedClipSource`.<br>• A temporary `LessonPage` adapter keeps the app compiling until item 10.<br>**DI:** register `AppDatabase` as a lazy singleton.<br>**Tests:** reference fixes only, in `router_test.dart` / `di_test.dart` | architect | – | yes (with 2) | AC18, AC22, AC27, AC28, AC29 | DONE |
| 2 | API | **Baseline instrumentation. Do this first, before any behaviour change.**<br>• Add debug-only timing logs (`kDebugMode`, the project `Logger`; **sizes and durations only**, no paths or names, NFR6):<br>&nbsp;&nbsp;– `TranscriptionRepositoryImpl`: uploaded bytes; extraction ms (from item 5 on); time to the last `onSendProgress`, which is the upload time; time from the end of the upload to the response, which is the server time.<br>&nbsp;&nbsp;– `LessonRepositoryImpl`: lesson call ms.<br>• Run 3 reference clips (about 30 s, 1:30 and 3:00; 720p or 1080p phone recordings) on Wi-Fi and on 4G. They must be **≤ 25 MB** so today's build accepts them. Add one 25–200 MB clip later for AC2.<br>• Record the baseline table in `handoff.md`. It gives the "before" numbers for Q10 | api-developer | – | yes (with 1) | NFR1, NFR2 (baseline) | DONE (measured on iOS Simulator / Wi-Fi only, no 4G or physical device available this session; also found and fixed a real bug — see handoff #2 — that made audio extraction always fail and silently fall back to full-video upload before this session) |
| 3 | API | **`AudioExtractor` on `ffmpeg_kit_flutter_new_audio`.** File: `lib/features/lesson/data/datasources/audio_extractor.dart`. It is the **only** file that imports the package (NFR7).<br>`extract(clipPath, outputDir, onSession)`:<br>1. `FFprobeKit.getMediaInformation`. No audio stream → `NoAudioTrack`.<br>2. Stream copy with `executeWithArgumentsAsync(['-y','-i',in,'-vn','-map','0:a:0','-c:a','copy',out])`. The output is `.m4a` for aac, `.webm` for opus/vorbis, `.mp3` for mp3.<br>3. Any other codec, or a failed copy, → re-encode with `-c:a aac -b:a 64k -ac 1 -ar 16000` → `.m4a` (NFR3).<br>4. Success → `AudioExtracted(path, extension, bytes)`.<br>5. Both steps fail, or the plugin throws → delete any partial output and return `ExtractionFailed`.<br>`cancel()` calls `FFmpegKit.cancel(sessionId)`; the result is then `ExtractionCancelled` and partial output is deleted.<br>• Use argument lists only, never command strings, so paths with spaces or quotes are safe.<br>• In release builds, turn FFmpeg log and statistics callbacks off and set the log level to quiet. In debug builds, never forward FFmpeg output: it contains paths (NFR6).<br>• Check on an Android device and an iOS device or simulator that copy, re-encode, no-audio and cancel all work (manual, logged in `handoff.md`). | api-developer | 1 (package + ADR-0007) | yes (with 6, 7) | AC1, AC3, AC4, AC5, AC6, AC11 | DONE (+ review round 1 MAJOR fix: the outer `on Object` catch in `extract()` now logs `error.runtimeType` + stack trace via the project `Logger`, no paths/content, see handoff) |
| 4 | — | **Dropped (Q1 resolved).** This was the native iOS extractor. Item 3 now covers both platforms. The number is intentionally unused | – | – | – | – | DROPPED |
| 5 | API | **Transcription: audio-only upload + progress.**<br>• `TranscriptionApi.transcribe` gains a `ProgressCallback? onSendProgress` parameter, passed to `_dio.post`.<br>• `TranscriptionRepositoryImpl.transcribe`, in order:<br>&nbsp;&nbsp;1. The clip exists, else `ClipNotFoundFailure`.<br>&nbsp;&nbsp;2. Already cancelled? → `UnknownFailure`.<br>&nbsp;&nbsp;3. `onProgress(preparingAudio)`, then extract into `getTemporaryDirectory()/transcription_audio/`.<br>&nbsp;&nbsp;4. `NoAudioTrack` → `Ok(TimedTranscript(segments: []))`; the Cubit then emits `noSpeech` (FR5).<br>&nbsp;&nbsp;5. `AudioExtracted` → upload the audio file, with filename `<basename>.<ext>`.<br>&nbsp;&nbsp;6. `ExtractionFailed` → the FR4 fallback: today's extension map and the 25 MB check, applied to the original.<br>&nbsp;&nbsp;7. `ExtractionCancelled` → `UnknownFailure`.<br>&nbsp;&nbsp;8. Size check on the file being uploaded.<br>&nbsp;&nbsp;9. Upload with `onSendProgress` → `onProgress(uploading(sent/total))`. When `sent == total` → `onProgress(processing)`.<br>&nbsp;&nbsp;10. In a `finally` block, delete the temp audio (FR5a).<br>• `CancellationSignal` also triggers `extractor.cancel`.<br>• Keep the injectable seams (`fileExists`, `fileSize`). Add `AudioExtractor` and a `tempDirProvider` as constructor dependencies, so the DI wiring stays simple.<br>• Update the doc on the `TranscriptionRepository` interface and add `transcription_progress.dart`.<br>• Update the `errorClipTooLargeToTranscribe` copy (FR3, en + vi) | api-developer | 2, 3 | yes (with 6, 7) | AC1–AC7, AC8 (data side), AC10, AC11 | DONE (+ review round 1 MAJOR fix: the `on Object` catch around temp-dir creation + `_extractor.extract(...)` now logs `error.runtimeType` + stack trace via the project `Logger`, no paths/content, see handoff) |
| 6 | API | **Saved lessons data layer (lesson feature).**<br>**`ClipFingerprinter.fingerprint(path)`:** SHA-256 (`crypto`) over `size ‖ first 1 MiB ‖ last 1 MiB`, in `Isolate.run`, as lower-case hex.<br>**`ClipFileStore`:**<br>• `copyIn(sourcePath, fingerprint, ext)` → a relative path `clips/<fp>.<ext>`;<br>• `resolve(relative)` → an absolute path, or null if the file is missing;<br>• `delete(relative)`;<br>• the base dir is `getApplicationSupportDirectory()`, injectable.<br>**`SavedLessonRepository` + `SavedLessonRepositoryImpl`:**<br>• `save` is idempotent per fingerprint. Otherwise it copies the video, then inserts the clip, lines and vocabulary in **one transaction**. On any error it deletes the copied file and returns `Err(LocalStorageFailure())` (AC20).<br>• `findByFingerprint` and `findById` map rows → `SavedLesson`, with the resolved `videoPath` (null when the file is missing, FR17).<br>**Mapper:** `data/models/saved_lesson_mapper.dart`.<br>List the DI registrations in `handoff.md` **Notes** | api-developer | 1 | yes (with 3, 5, 7) | AC13, AC16–AC18, AC20, AC21 | DONE |
| 7 | API | **Home history data layer.**<br>• `learned_words_day.dart` → `LearnedWordsDay { day, lessons: List<StudiedLesson> }` and `StudiedLesson { lessonId, title, savedAt, words }`. **Q2 default A8.**<br>• `LessonHistoryRepository.watchByDay()` uses a drift `select(savedClips)` with a left outer join to `vocabEntries`, as a watch stream. Order by `created_at DESC, position ASC`.<br>• Group into local calendar days, newest first.<br>• Stream errors become `Err(LocalStorageFailure())`, logged without content.<br>• `home` must not import `features/lesson`.<br>• Change `HomeDaySection` only as much as it needs to compile; the full UI is item 12 | api-developer | 1, **Q2** | yes (with 3, 5, 6) | AC14, AC18, AC23, AC24 | DONE |
| 8 | LOGIC | **`LessonCubit`: source, cache-first, stages, save.**<br>**Constructor:** takes a `LessonSource` and `SavedLessonRepository`. DI: `registerFactoryParam<LessonCubit, LessonSource, void>`.<br>**`load()` with a `SavedLessonSource`:** call `findById`.<br>• `Ok(lesson)` → `ready` with lines, vocabulary, `videoPath` and `savedLessonId`.<br>• `Ok(null)` or `Err` → `transcriptionFailure(SavedLessonNotFoundFailure)`, with `canRetry == false`.<br>**`load()` with an `ImportedClipSource`:**<br>• Emit `videoPath = path`, then fingerprint the clip and call `findByFingerprint`.<br>• A hit → `ready` from the cache (FR12).<br>• A miss, or a fingerprint/DB error, → today's pipeline, with `onProgress` mapped to `transcriptionStage` and `uploadPercent`. Emit only when the stage or the **integer percent** changes (NFR4).<br>**Saving:** when the network path reaches `ready`, call `unawaited(_save(...))`. On `Ok` it only sets `savedLessonId`; there is no user-visible error (FR14). Save at most once per Cubit.<br>**`retry()`** resets the progress to 0.<br>Keep `isClosed` checks after every await, and keep the re-entry guards | logic-developer | 5, 6 | no | AC5, AC8–AC11, AC13, AC15–AC17, AC19–AC22 | DONE |
| 9 | LOGIC | **`HomeCubit`.**<br>• `HomeState { status: loading \| ready \| failure, days, failure }`.<br>• `start()` subscribes to `watchByDay()`. A second `start()` is ignored.<br>• Cancel the subscription in `close()`.<br>• Register it as a factory | logic-developer | 7 | yes (with 8) | AC14, AC18, AC23, AC24 | DONE |
| 10 | UI | **Lesson page wiring for sources and saved lessons.**<br>• `LessonPage({required LessonSource source})`.<br>• `LessonView` creates the `VideoPlayerController` when `state.videoPath` first becomes non-null (a `BlocListener` with `listenWhen` on `videoPath`). A missing file shows "Video unavailable" (FR17).<br>• `SavedLessonNotFoundFailure` → `ErrorView` with no retry (AC22).<br>• Remove the temporary adapter from item 1.<br>• Progress updates never rebuild the video subtree (AC9) | ui-developer | 8 | no (same file as 11) | AC9, AC15, AC16, AC21, AC22 | DONE |
| 11 | UI | **Transcription progress UI (F4).**<br>• `LessonLoadingView({required String message, double? progress})`: determinate bar + "N%", wrapped in `Semantics` (AC12).<br>• Stage mapping:<br>&nbsp;&nbsp;– `preparingAudio` → `lessonPreparingAudio`;<br>&nbsp;&nbsp;– `uploading` → `lessonUploadingProgress(percent)`, or `lessonUploading` when the total is unknown;<br>&nbsp;&nbsp;– `processing` → `lessonTranscribingMessage`.<br>• ARB keys in en + vi.<br>• No overflow at text scale 2.0 | ui-developer | 8, 10 | no | AC8, AC10, AC12 | DONE |
| 12 | UI | **Home with real data (F5).**<br>• `HomePage` provides `HomeCubit` (`..start()`).<br>• State mapping:<br>&nbsp;&nbsp;– `loading` → `LoadingView`;<br>&nbsp;&nbsp;– `failure` → `ErrorView`, with the pinned "Choose a clip" bar kept (AC24);<br>&nbsp;&nbsp;– `ready` → `HomeView(days, onChooseClip, onOpenLesson)`.<br>• New `home_lesson_entry.dart`: a tappable title row (≥ 48 dp, ellipsized, with semantics) followed by its `HomeWordTile`s.<br>• `onOpenLesson(id)` → `context.push(AppRoutes.savedLessonPath(id))`.<br>• Keep the `_HomeEmptyBody` padding behaviour.<br>• **Q2 default A8** | ui-developer | 9, **Q2** | yes (with 10–11, 13) | AC14, AC15, AC18, AC23, AC24 | DONE |
| 13 | UI | **Letterbox backdrop and control-bar margin (F6, F7). Q8 and Q9 resolved.**<br>**`FixedAspectVideoFrame`:**<br>• Remove the `ColoredBox(glass.videoBackdrop)` so the 16:9 box is fully transparent.<br>• Move the `ClipRRect(glass.radius)` from the 16:9 box onto the fitted picture, so the corners follow the picture.<br>• `overlay` still covers the whole 16:9 box.<br>• Update the doc comment.<br>**`videoBackdrop`:** it now has no users. Default: remove the token from `GlassTokens` (fields, `copyWith`, `lerp`), remove `AppPalette.videoBackdropLight` / `videoBackdropDark`, and update the mention in ADR-0006.<br>**Control bar:** wrap the `GlassSurface` in `ClipPlaybackControls` and `_LessonPlaybackControls` in `Padding(horizontal: Spacing.s12)`. Spacing between buttons is unchanged, and the glass outline is untouched.<br>Fix references in `clip_preview_player_test.dart` only if its finders break | ui-developer | – | yes (any time) | AC25, AC26 | DONE |
| 14 | TEST | **Existing-suite reference fixes only (no new cases or files).**<br>Run `flutter test` and fix only the references broken by items 1 and 5–13:<br>• `di_test.dart`: new registrations; the DB and FFmpeg must not initialise;<br>• `router_test.dart`: the new route and `LessonSource`;<br>• `clip_import_flow_test.dart`: stub `SavedLessonRepository` + `TranscriptionRepository`;<br>• `clip_preview_player_test.dart`.<br>Add no assertions, cases or test files (Q11). Add a shared stub to `test/helpers/mocks.dart` only if it is needed to compile | test-engineer | 1, 5–13 | no | AC29 | DONE |
| 15 | — | **Dropped (Q11 resolved).** These were the new unit tests. The number is intentionally unused | – | – | – | – | DROPPED |
| 16 | — | **Dropped (Q11 resolved).** These were the new widget tests. The number is intentionally unused | – | – | – | – | DROPPED |
| 17 | TEST | **Manual verification: not an automated-test task.** Run on an Android device and an iOS device (or simulator, iOS ≥ 15).<br>**Timing and quality:**<br>• Rerun item 2's reference clips, plus one 25–200 MB clip, a `.mov`, a `.webm` (Android), a clip with no audio track and a clip with non-AAC audio.<br>• Record the "after" timings next to the baseline (NFR1/NFR2, Q10).<br>• Compare the transcripts with the baseline (NFR3).<br>**Progress:** check the stages, cancel during extraction and during upload, and check that the temp dir is empty afterwards (AC6).<br>**Saved lessons:**<br>• Reopen from Home in airplane mode; kill and relaunch.<br>• Re-import the same clip; import a different clip with the same name.<br>• Delete a stored video copy by hand → "Video unavailable".<br>**UI:**<br>• Text scale 2.0 in portrait and landscape; TalkBack and VoiceOver on the progress bar.<br>• 9:16, 16:9 and 2.39:1 clips with no dark backdrop, in light and dark mode; the 12 dp control-bar inset on a 360 dp screen.<br>**Licensing and size:**<br>• The FFmpeg notices appear on the licenses page (AC28).<br>• Record the APK size delta with `flutter build apk --analyze-size`, and the IPA delta if available, in ADR-0007 and `handoff.md`.<br>Save screenshots to `docs/tasks/TASK-006/screenshots/` | test-engineer | 1–14 | no | AC1–AC28 | PARTIAL |

**Item 17 partial result (orchestrator, iOS Simulator only, 2026-12-06):** no Android device/emulator available in this environment (same limitation as TASK-004). Verified so far, with real network calls (no mocks) on the iPhone 17 Pro Max simulator:
- Full pipeline on a real clip (`IMG_0065.MP4`, 70830 bytes): extraction (352ms) → upload (only 2153 bytes sent, **97% smaller** than the original file) → transcription (server 322ms) → lesson generation (1817ms). Confirms the `createTemp` fix actually ships audio-only uploads end to end, not just in isolation.
- **Persistence confirmed at the database level** (bypassing a flaky shared-simulator UI issue, see below): inspected `cliplingo.sqlite` directly with `sqlite3` — `saved_clips` has 1 row (correct fingerprint, display name, size, a `clips/<hash>.mp4` relative path), `lesson_lines` has 1 row, `vocab_entries` has 6 rows, and the referenced video copy file exists on disk at the expected path. This confirms FR-level "lesson saved + video copied locally" without needing a re-transcribe.
- **Not verified in this pass** (environment limits, not known defects): Android entirely (no device); airplane-mode reopen; kill-and-relaunch reopen flow via UI (DB-level proof above stands in for this); cancel-mid-extraction/upload; delete-stored-video-by-hand → "Video unavailable"; TalkBack/VoiceOver; text-scale 2.0 in landscape; 9:16/16:9/2.39:1 clips visually (no dark backdrop); the 12dp control-bar inset visually; `.mov`/`.webm`/no-audio/non-AAC-audio clips; licenses page. Attempted repeated screenshots of the Lesson/Home UI but the simulator (shared with several other concurrent projects/sessions on this machine) had a stuck system Photos-picker overlay that `simctl terminate` + relaunch didn't clear — confirmed via `ps`/screenshots this wasn't caused by our app's code (our harness never calls the picker), so treated as environment flakiness, not a product bug. A dedicated simulator or physical device is recommended to finish the remaining checklist before merge.
- APK size delta already recorded in ADR-0007 / handoff entry #1 (architect) and entry #2 (api-developer): +22.3MB / +113% arm64-v8a debug. IPA delta not measured (no Apple signing certificate in this environment).

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED` · `DROPPED`. Each agent updates only its own rows.

**Order:**
1. Items 1 and 2.
2. Items 3, 6 and 7 in parallel; item 7 waits for Q2.
3. Item 5.
4. Items 8 and 9.
5. Item 10, then item 11. Item 12 runs after item 9. Item 13 can run at any time.
6. Item 14.
7. Item 17.

**Shared-file rule for parallel items:**
- Only one agent at a time edits these files: `pubspec.yaml`, `ios/Podfile`, `project.pbxproj`, `android/app/build.gradle.kts`, `lib/app/di.dart`, `lib/app/router.dart`, `lib/app/app_routes.dart`, `lib/app/bootstrap.dart`, `lib/l10n/arb/*.arb` and `lib/core/error/failure*.dart`.
- Item 1 makes the first pass and adds every package and platform change.
- Items 3, 5, 6, 7, 12 and 13 run in parallel. They list the DI registrations and ARB keys they need under **Notes** in `handoff.md`, and the orchestrator applies them in one pass.
- Items 10 and 11 both edit `lesson_page.dart`, so they run one after the other.

## Interfaces agreed between layers
```dart
// lib/features/lesson/domain/entities/lesson_source.dart
sealed class LessonSource extends Equatable { const LessonSource(); }
final class ImportedClipSource extends LessonSource {
  const ImportedClipSource({required this.clipPath, required this.displayName});
  final String? clipPath;        // null/blank -> ClipNotFoundFailure (TASK-004 AC20)
  final String displayName;      // ImportedClip.name, or basename for a String extra
}
final class SavedLessonSource extends LessonSource {
  const SavedLessonSource(this.lessonId);
  final int lessonId;
}

// lib/features/lesson/domain/entities/transcription_progress.dart
enum TranscriptionStage { preparingAudio, uploading, processing }
final class TranscriptionProgress extends Equatable {
  const TranscriptionProgress(this.stage, {this.fraction});
  final TranscriptionStage stage;
  final double? fraction;        // 0.0..1.0, only for `uploading` with a known total
}

// lib/features/lesson/domain/repositories/transcription_repository.dart (changed)
Future<Result<TimedTranscript>> transcribe(
  String clipPath, {
  CancellationSignal? cancellation,
  void Function(TranscriptionProgress progress)? onProgress,
});
// A clip with no audio stream -> Ok(TimedTranscript(segments: [])), no upload.

// lib/features/lesson/data/datasources/audio_extractor.dart
// The only importer of package:ffmpeg_kit_flutter_new_audio.
sealed class AudioExtractionResult { const AudioExtractionResult(); }
final class AudioExtracted extends AudioExtractionResult {
  const AudioExtracted({required this.path, required this.extension, required this.bytes});
  final String path; final String extension; /* 'm4a' | 'webm' | 'mp3' */ final int bytes;
}
final class NoAudioTrack extends AudioExtractionResult { const NoAudioTrack(); }
final class ExtractionFailed extends AudioExtractionResult { const ExtractionFailed(); }
final class ExtractionCancelled extends AudioExtractionResult { const ExtractionCancelled(); }
class AudioExtractor {
  /// Probes, stream-copies (or re-encodes to 16 kHz mono AAC), never throws.
  Future<AudioExtractionResult> extract(String clipPath, {required String outputDir});
  /// Cancels the in-flight FFmpeg session started by [extract], if any.
  Future<void> cancel();
}

// lib/features/lesson/data/datasources/transcription_api.dart (changed)
Future<TranscriptionResponseDto> transcribe(String filePath, {
  required String uploadFileName, CancelToken? cancelToken, ProgressCallback? onSendProgress});

// lib/features/lesson/domain/entities/saved_lesson.dart
final class SavedLesson extends Equatable {
  const SavedLesson({required this.id, required this.fingerprint, required this.displayName,
    required this.videoPath, required this.lesson, required this.createdAt});
  final int id;
  final String fingerprint;
  final String displayName;
  final String? videoPath;       // absolute; null when the stored copy is missing (FR17)
  final ClipLesson lesson;
  final DateTime createdAt;      // UTC
}

// lib/features/lesson/domain/repositories/saved_lesson_repository.dart
abstract interface class SavedLessonRepository {
  Future<Result<String>> fingerprintOf(String clipPath);          // Err(ClipNotFoundFailure | LocalStorageFailure)
  Future<Result<SavedLesson?>> findByFingerprint(String fingerprint);
  Future<Result<SavedLesson?>> findById(int id);
  /// Idempotent per fingerprint. Copies the video, then writes all rows in
  /// one transaction; on error deletes the copy -> Err(LocalStorageFailure).
  Future<Result<SavedLesson>> save({
    required String sourceClipPath,
    required String fingerprint,
    required String displayName,
    required ClipLesson lesson,
  });
}

// LessonState (changed). New fields, all in props and copyWith:
//   TranscriptionStage? transcriptionStage;   // set only while status == transcribing
//   int? uploadPercent;                        // 0..100 while stage == uploading and total known
//   String? videoPath;                         // import: clip path at once; saved: after findById
//   int? savedLessonId;                        // set when loaded from / saved to the DB
// LessonCubit public API unchanged: load(), retry(), positionChanged(Duration).
// DI: registerFactoryParam<LessonCubit, LessonSource, void>.

// lib/features/home/domain/entities/learned_words_day.dart (changed; Q2 default)
final class StudiedLesson extends Equatable {
  const StudiedLesson({required this.lessonId, required this.title,
    required this.savedAt, required this.words});
  final int lessonId; final String title; final DateTime savedAt; // local
  final List<LearnedWord> words;
}
final class LearnedWordsDay extends Equatable {
  const LearnedWordsDay({required this.day, required this.lessons});
  final DateTime day;                       // local date
  final List<StudiedLesson> lessons;        // newest first
}

// lib/features/home/domain/repositories/lesson_history_repository.dart
abstract interface class LessonHistoryRepository {
  Stream<Result<List<LearnedWordsDay>>> watchByDay();   // newest day first
}

// HomeCubit: start(); HomeState { HomeStatus status (loading|ready|failure),
//   List<LearnedWordsDay> days, Failure? failure }
// HomeView({required days, required onChooseClip, required ValueChanged<int> onOpenLesson})

// Routes
// AppRoutes.savedLesson = '/lesson/:id'; static String savedLessonPath(int id) => '/lesson/$id';
// LessonPage({required LessonSource source})
```

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| R1 FFmpeg behaves differently per device or container (rotation metadata, odd containers, probe failures) | Some clips are not faster | Re-encode step, then the FR4 fallback to today's upload; manual matrix in item 17 |
| R2 Re-encoding is slower than stream copy | Rare clips take a few extra seconds in "Preparing audio…" | Only non-AAC/Opus/Vorbis/MP3 audio is re-encoded, at 16 kHz mono 64 kbit/s, which is fast for ≤ 3 min |
| R3 `onSendProgress` counts bytes written to the socket, so OS buffering can show 100 % early, and a small audio upload finishes in about 1 s | Progress looks jumpy or brief | Switch to "Transcribing…" at 100 %; documented as expected (FR8); Q3 |
| R4 Fingerprint collision (partial hash) | A wrong lesson is shown for a different clip | Hashing size + head + tail makes it negligible; Q4 offers a full hash |
| R5 `configureDependencies` runs in `di_test.dart` with no platform channels | Tests crash if the DB, `path_provider` or FFmpeg initialise eagerly | Lazy singletons and drift's lazy executor; directories resolved on first use; no FFmpegKit calls at registration time; checked in item 14 |
| R6 Video copies fill storage (up to 200 MB each) and land in iCloud backups | User complaints, App Store review | Q7; ADR-0008 records the policy; exclude `clips/` from backup if confirmed; a delete UI as a follow-up |
| R7 A later schema change ships without a migration | Data loss on update | `schemaVersion` + `drift_dev schema dump` from v1. Migration tests are a future decision, since tests are out of scope here |
| R8 iOS absolute container paths change between installs and updates | Saved videos appear "missing" after an update | Store relative paths only, and resolve them at read time |
| R9 The save copy (up to 200 MB) runs while the user studies | Brief I/O and possible jank | Async native file copy; save is fire-and-forget after `ready` |
| R10 Many files are touched across layers in parallel | Merge conflicts | The shared-file rule above; items 10 and 11 run one after the other |
| R11 Once audio is fixed, the `generating` (LLM) phase becomes the bottleneck | The PO still finds it slow | Item 2 logs the lesson time; report it in handoff; possible follow-up (A2) |
| R12 No automated tests for the DB, cache and extraction logic (Q11) | Regressions in persistence are caught late | Small, pure mappers; code review against the spec; a thorough manual matrix in item 17; `Result` everywhere; tests can be added in a later task |
| R13 LGPL compliance: on iOS the FFmpeg frameworks must be dynamically linked and the notices shipped | Legal and licensing exposure | Check in item 1 that the xcframeworks in the archive are dynamic; list notices on the licenses page (AC28); never add `*_gpl` / full variants; ADR-0007 records the obligations |
| R14 Size increase from the bundled FFmpeg libraries | Bigger downloads | Use the `_audio` variant (not full); measure and record in ADR-0007; Play Store AAB splits per ABI |
| R15 iOS minimum raised to 15.0 | iOS 14 users can no longer update | User decision (Q1); recorded in ADR-0007 and the release notes |
| R16 Single-maintainer community fork (upstream FFmpegKit is no longer developed) | The package may be abandoned later | Pin `^3.0.0` and avoid the 4.x beta; keep the package isolated behind `AudioExtractor`; the exit plan (native channel) is in ADR-0007 |

## Verification
- Commands: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` (existing suite only), `cd ios && pod install`, `flutter build apk --debug --dart-define-from-file=config/dev.json`, `flutter build apk --analyze-size --dart-define-from-file=config/dev.json` (size delta for ADR-0007), and an iOS build with a deployment target of 15.0.
- Manual checks: plan item 17. That covers the before/after timing table from items 2 and 17, the transcript-quality comparison, offline reopen, persistence across restarts, the progress stages and a11y, the transparent backdrop and the control-bar margin on both players, and the licenses page.
