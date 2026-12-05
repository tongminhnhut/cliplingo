# features/lesson/

The study screen (TASK-003, reshaped by TASK-004). It takes a clip path, transcribes the clip with timestamps (Groq `/audio/transcriptions`, `verbose_json`), generates pinyin + Vietnamese per segment and a "New words" list (Groq `/chat/completions`, strict JSON schema), and plays the video with a script that follows playback. This module also owns transcription: `features/transcription` was folded in here (ADR-0005).

- `domain/`: `TranscriptSegment`, `TimedTranscript`, `LessonLine`, `ClipLesson` (+ `kMaxVocabEntries`), `VocabEntry`; the `TranscriptionRepository` and `LessonRepository` interfaces; `active_line.dart` (`activeLineIndexAt`, a pure binary search). Pure Dart + `equatable` (and `core/cancellation`, `core/error`).
- `data/`: `TranscriptionApi` and `LessonApi` (the only files that know the wire contracts and attach the Groq key, per request), `lesson_prompt.dart`, DTOs (json_serializable; the transcription mapper cleans segments, the lesson mapper merges AI output into the segments by id), and `TranscriptionRepositoryImpl` / `LessonRepositoryImpl` (pre-checks, cancellation bridge, error pre-mapping; `Result`, never throws).
- `presentation/`: `LessonCubit`/`LessonState` (orchestrates transcribe -> generate, tracks the active line; no `dio`, no Flutter, no `video_player`), `LessonPage` + `LessonView` (owns the `VideoPlayerController` and reports positions to the Cubit), and `widgets/` (`LessonVideoPlayer` renders an external controller, `LessonScriptView`, `LessonLineTile`, `LessonFailureBanner`, `LessonLoadingView`, `LessonVocabSection`).

This feature takes a plain `String? clipPath`. It never imports `features/clip_import`; `app/router.dart` maps the route `extra` (`ImportedClip` or `String`) to the path.

Lesson content is read-only. Editing, persistence and caching are follow-ups.

Decisions: `docs/adr/0003-transcription-api-integration.md`, `docs/adr/0004-lesson-generation-llm.md`, `docs/adr/0005-synced-study-screen.md` (supersedes parts of both).
