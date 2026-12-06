# features/lesson/

The study screen (TASK-003, reshaped by TASK-004 and TASK-006). It takes a `LessonSource`:
- `ImportedClipSource(clipPath, displayName)`: a freshly picked clip. The feature checks the local cache by fingerprint. On a miss it extracts the audio, transcribes it with timestamps (Groq `/audio/transcriptions`, `verbose_json`), generates pinyin + Vietnamese per segment and a "New words" list (Groq `/chat/completions`, strict JSON schema), then saves the lesson locally.
- `SavedLessonSource(lessonId)`: reopens a saved lesson from the local DB, offline.

In both cases the video plays with a script that follows playback. This module also owns transcription: `features/transcription` was folded in here (ADR-0005).

- `domain/`: `TranscriptSegment`, `TimedTranscript`, `LessonLine`, `ClipLesson` (+ `kMaxVocabEntries`), `VocabEntry`, `LessonSource`, `SavedLesson` and `TranscriptionProgress`/`TranscriptionStage`. Repository interfaces: `TranscriptionRepository`, `LessonRepository` and `SavedLessonRepository`. Plus `active_line.dart` (`activeLineIndexAt`, a pure binary search). Pure Dart + `equatable` (and `core/cancellation`, `core/error`).
- `data/datasources/`:
  - `TranscriptionApi` and `LessonApi` are the only files that know the wire contracts and attach the Groq key, per request.
  - `AudioExtractor` is the **only** importer of `ffmpeg_kit_flutter_new_audio` (ADR-0007).
  - `ClipFingerprinter` computes the partial SHA-256 in an isolate.
  - `ClipFileStore` holds the private video copies under `clips/` (ADR-0008).
- `data/models/`: DTOs (json_serializable). The transcription mapper cleans segments, and the lesson mapper merges AI output into the segments by id. `saved_lesson_mapper.dart` maps drift rows to entities.
- `data/repositories/`: `TranscriptionRepositoryImpl`, `LessonRepositoryImpl` and `SavedLessonRepositoryImpl`. They do the pre-checks, bridge cancellation, pre-map errors and return `Result`; they never throw.
- `presentation/`:
  - `LessonCubit`/`LessonState`: cache-first load, transcribe → generate, upload progress and the active line. No `dio`, no `drift`, no Flutter, no `video_player`.
  - `LessonPage` + `LessonView`: create the `VideoPlayerController` from `state.videoPath` and report positions to the Cubit.
  - `widgets/`: `LessonVideoPlayer`, `LessonScriptView`, `LessonLineTile`, `LessonFailureBanner`, `LessonLoadingView`, `LessonVocabSection`.

This feature never imports `features/clip_import` or `features/home`. `app/router.dart` maps the route `extra` (`ImportedClip` or `String`) to an `ImportedClipSource`, and `/lesson/:id` to a `SavedLessonSource`. Saved lessons live in the shared `core/database`.

Lesson content is read-only. Editing, deleting saved lessons and re-transcribing are follow-ups.

Decisions: `docs/adr/0003-transcription-api-integration.md`, `docs/adr/0004-lesson-generation-llm.md`, `docs/adr/0005-synced-study-screen.md` (supersedes parts of both), `docs/adr/0007-audio-extraction-before-transcription.md`, `docs/adr/0008-local-lesson-persistence.md`.
