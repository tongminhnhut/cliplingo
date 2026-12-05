# ADR-0005: Synced study screen (transcription folded into lesson)

- **Date:** 2026-12-05
- **Status:** Accepted
- **Task:** TASK-004 (plan item #1)

## Context
TASK-004 removes the Transcript screen. Confirming a clip now opens one study screen that transcribes the clip, generates the lesson automatically, and plays the video with a script (pinyin, hanzi, Vietnamese) whose active line follows playback. More clip formats (`mp4, m4v, mov, webm`) must be importable and transcribable. TASK-003 (PR #3) is not merged; its code is on this branch and is changed in place (spec Q15). ADR-0003 and ADR-0004 isolated `features/transcription` and `features/lesson` from each other through route `extra` values; with one screen that needs both, that split no longer fits.

## Decision
1. **Module structure: fold `transcription` into `lesson`.** `features/transcription/{data,domain}` move under `features/lesson/` (`git mv`, history kept). The transcription presentation layer, `Transcript` entity and README are deleted, and the folder is removed. The module keeps the name `lesson` (route `/clip/lesson`, `LessonPage`, `LessonCubit`) to avoid churn. `LessonCubit` depends only on its own feature's repository interfaces (`TranscriptionRepository`, `LessonRepository`), so "features never import each other" still holds. `features/lesson` still takes a plain `String? clipPath`; `app/router.dart` maps `extra` (`ImportedClip` | `String` | null) to it, so it never imports `features/clip_import`.
2. **Pipeline shape: two Groq calls, orchestrated by `LessonCubit`.** (a) `/audio/transcriptions` with `response_format=verbose_json` returns timed segments; (b) one `/chat/completions` per clip receives `{"segments":[{id,text}]}` and returns `{segments:[{id,pinyin,translation}], vocabulary}`. The Cubit runs them in sequence (no combined repository method, no use case; spec A2, A3) so the UI can show phase-specific progress, show hanzi-only lines before translations, and retry only the failed step (a lesson retry never re-uploads).
3. **Timing authority.** Whisper segment times and hanzi are authoritative. The data layer cleans segments (trim, drop blank, drop silence by `no_speech_prob > 0.6 && avg_logprob < -1.0`, clamp, sort, re-index `0..n-1`). The LLM only adds pinyin, translation and vocabulary, merged by id on the client: first entry per id wins, unknown ids and duplicates are ignored, unaligned lines stay hanzi-only. Zero aligned lines is `LessonGenerationFailure`.
4. **Sync mechanics.** `LessonView` owns the `VideoPlayerController` (create, lifecycle pause, dispose) and pushes positions to `LessonCubit.positionChanged(Duration)`. A pure `activeLineIndexAt(lines, position)` in `domain/` (binary search, largest `i` with `start <= position`, else null) computes the active line; the Cubit emits only when the index changes. `LessonVideoPlayer` becomes a stateless renderer of an external controller. The Cubit never imports Flutter, `dio` or `video_player`.
5. **Formats.** Import accepts `{mp4, mov, m4v, webm}`. Transcription maps the extension to an upload filename extension (`kTranscriptionUploadExtensions`): `mp4`/`webm` keep their name; `mov`/`m4v` (ISO-BMFF) are uploaded byte-for-byte with a `.mp4` filename, pending a manual check against Groq (spec Q2). Anything else fails before upload with `UnsupportedTranscriptionFormatFailure`. On-device audio extraction is the recommended follow-up (spec Q3), which would also remove the 25 MB problem.
6. **Superseded.** ADR-0003 §5 (mp4-only pre-check) and §10 (Transcript screen, `features/transcription` isolation). ADR-0004 §1 (input = raw transcript), §10 (`ClipLessonArgs`, `MissingTranscriptFailure`), §11 (the player now renders an external controller). Both ADRs carry a "Partially superseded by ADR-0005" status line. Every other decision in them (dev-only key and release blocker, no sensitive logging, timeouts, strict schema, prompt-injection stance, no cache or auto-retry) still applies.

## Consequences
- One tap from Import to a playing, synced lesson. Each visit costs one upload plus one chat call; a lesson retry costs only the chat call.
- `features/lesson` is larger (two APIs, two repositories). If another screen needs transcription, extract it again as a provider module (see Alternatives).
- The script is a non-lazy `SingleChildScrollView` + `Column` with a `GlobalKey` per line so `Scrollable.ensureVisible` can follow the active line (spec A10). Bounded by the 3-minute import limit (about 80 lines); no new package.
- Highlight latency is bounded by `video_player`'s position updates (about 500 ms); the UI may poll every 200 ms while playing if needed (plan R3).
- `mov`/`m4v` transcription depends on an undocumented server behavior until Q2 is verified.
- `MissingTranscriptFailure`, `ClipLessonArgs` and `AppRoutes.clipTranscript*` no longer exist.

## Alternatives considered
- **Keep `features/transcription/{data,domain}` as a provider module** with a one-way `lesson -> transcription/domain` dependency: smaller diff, but an explicit exception to the isolation rule for a module with a single consumer. Rejected for now; it is the extraction path if a second consumer appears.
- **Rename `lesson` to `study`:** clearer name, but churn across routes, ARB keys, tests and docs. Rejected (spec Q10 default).
- **A single LLM call from audio:** Groq chat models do not accept audio, and only the transcription endpoint returns timestamps. Not possible.
- **One chat call per segment:** cost, latency and rate limits scale with line count. Rejected.
- **Let the LLM re-segment the transcript:** loses the timing link to the video. Rejected.
- **A combined `prepareLesson` repository method or use case:** hides the phases from the UI and makes partial retry harder; only one consumer exists. Rejected (spec A3).
- **The Cubit owns or polls the player:** would pull `video_player` into the Cubit. Rejected in favor of the widget pushing positions (same precedent as `ClipImportCubit.previewLoaded`).
- **`scrollable_positioned_list` for a lazy synced list:** a new dependency for a list bounded to about 80 items. Rejected (spec A10).
