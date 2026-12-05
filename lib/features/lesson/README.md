# features/lesson/

Turns a clip's raw Mandarin transcript into a read-only lesson (TASK-003): the clip's video on top, then one card per sentence (pinyin, hanzi, Vietnamese) and a short "New words" list. One Groq chat-completion call (`openai/gpt-oss-120b`, strict JSON schema) generates everything.

- `domain/`: `ClipLesson`, `LessonSentence`, `VocabEntry`, `kMaxVocabEntries`, and the `LessonRepository` interface. Pure Dart + `equatable` (and `core/cancellation`, `core/error`).
- `data/`: `LessonApi` (the only file that knows the wire contract and attaches the Groq key, per request), `lesson_prompt.dart` (system prompt + JSON schema), DTOs (json_serializable; `ClipLessonDto.toEntity()` applies the FR10 cleaning), and `LessonRepositoryImpl` (cancellation bridge, response validation, `json_validate_failed` pre-mapping; `Result`, never throws).
- `presentation/`: `LessonCubit`/`LessonState` (no `dio`, no Flutter; cancels via `CancellationSignal` in `close()`), `LessonPage` + `LessonView`, and `widgets/` (including the feature-local `LessonVideoPlayer`).

This feature takes plain values (`String? clipPath`, `String? transcript`). It never imports `features/transcription` or `features/clip_import`; `app/router.dart` unpacks the `ClipLessonArgs` route `extra`.

Lesson content is read-only. Editing and persistence are a follow-up (spec Q3).

Decisions: `docs/adr/0004-lesson-generation-llm.md`.
