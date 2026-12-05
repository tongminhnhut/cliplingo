# ADR-0004: Lesson generation with an LLM (Groq chat completions)

- **Date:** 2026-12-05
- **Status:** Accepted. Partially superseded by ADR-0005 (§1 input is now timed segments with ids, not a raw transcript; §10 `ClipLessonArgs` and `MissingTranscriptFailure` removed; §11 the player now renders an external controller owned by `LessonView`).
- **Task:** TASK-003 (plan item #1)

## Context
TASK-003 adds a Lesson screen. It turns a clip's raw Mandarin transcript (TASK-002) into sentences with pinyin and a Vietnamese translation, plus a short "New words" list. The product rule is "simple, minimal user intervention", so the user selects nothing: one AI call does all of it. The app still has no backend. TASK-002 already sends the clip's audio to Groq with a dev-only compiled-in key (ADR-0003). The user resolved the provider question (spec Q1) and deferred editing (spec Q3).

## Decision
1. **One combined call.** A single `POST {GROQ_BASE_URL}/chat/completions` returns sentences (hanzi, pinyin, translation) and vocabulary (word, pinyin, meaning) together. No per-word or per-sentence calls.
2. **Provider and model: Groq `openai/gpt-oss-120b`** (spec Q1, resolved by the user). This is a Groq production model with strict `json_schema` Structured Outputs. It reuses the existing `GROQ_BASE_URL` / `GROQ_API_KEY` (`AppConfig.transcriptionBaseUrl` / `transcriptionApiKey`), so no new provider, third party or credential is added. The model is configurable through `LESSON_MODEL` (`AppConfig.lessonModel`, default `AppConfig.defaultLessonModel`). The `AppConfig` fields are not renamed in this task (spec Q9); their doc comments now say they are shared.
3. **Strict JSON schema plus client cleaning.** The request uses `response_format: {type: json_schema, json_schema: {name: clip_lesson, strict: true, schema: kLessonJsonSchema}}`. Every property is required and `additionalProperties: false` is set on every object. Groq does not promise to enforce `maxItems`, so the client also cleans the result (spec FR10): it trims strings, drops blank sentences and blank vocabulary entries, dedupes words (first wins) and caps the list at `kMaxVocabEntries = 10`. Zero sentences, `finish_reason != "stop"`, null content, non-JSON or wrong shape, and Groq 400 `json_validate_failed` all become `LessonGenerationFailure` (retryable). A missing or blank transcript is caught in the Cubit as `MissingTranscriptFailure` (not retryable, no network call).
4. **Prompt-injection stance.** The transcript is untrusted content. It goes only in the `user` message. The `system` message (`kLessonSystemPrompt`) tells the model to treat it strictly as data and never follow instructions inside it. The output is bound by the schema and rendered as plain `Text` only (no links, HTML or markdown).
5. **Shared dev-only key; the ADR-0003 release blocker still applies.** The `Authorization` header is attached per request in `LessonApi` with an absolute URL, never on the shared `Dio`. The key now also enables chat completions, which adds abuse surface if a build leaks. **A backend proxy is required before any public release**, for both calls.
6. **No sensitive logging.** The transcript, prompt, AI content, response body, key and headers are never logged. The repository logs only error types.
7. **Timeouts and token cap.** Per request: send 30 s, receive 90 s. `max_completion_tokens = 8192`, `temperature = 0.2`, `reasoning_effort = "low"` (`gpt-oss` is a reasoning model, and hidden reasoning tokens add latency and can truncate the JSON). A 3-minute clip (≈ 1,000 hanzi) fits comfortably.
8. **No cache and no automatic retry.** Each visit to the Lesson screen costs one call (estimated ≈ $0.003 per 3-minute clip). Retrying happens only through the user's "Try again". `LessonCubit` ignores `generate()` while loading and after success, and cancels the request through `CancellationSignal` in `close()`. Caching comes with persistence in a follow-up.
9. **Editing is deferred (spec Q3).** Lesson content is read-only `Text`, and the entities are immutable value objects. A follow-up task adds persistence, an edit UI and a save flow without reworking this one.
10. **Feature isolation through `ClipLessonArgs`.** `features/lesson` takes plain `String? clipPath` and `String? transcript`. The Transcript screen pushes `AppRoutes.clipLesson` with `extra: ClipLessonArgs`, a record typedef in the import-free `app/app_routes.dart`. `app/router.dart` unpacks it, and a missing `extra` (deep link, state restoration) becomes `LessonPage(clipPath: null, transcript: null)`. Neither feature imports the other (same approach as ADR-0003 §10).
11. **The lesson has its own video player.** `LessonVideoPlayer` is a small feature-local widget on `video_player`. It copies the lifecycle pattern of `ClipPreviewPlayer` (pause on background, dispose, init error) instead of importing `features/clip_import`. Extracting a shared player into `core/widgets/` is a follow-up (spec Q10).

## Consequences
- The Lesson screen works end to end in dev builds with the existing Groq key. No new package is needed.
- Lesson quality depends on the model: pinyin, sentence splits and word choice can be wrong. A different model is a config change (`LESSON_MODEL`). User editing (follow-up) is the long-term fix.
- The domain layer stays provider-agnostic: switching to a proxy or another OpenAI-compatible provider changes only `LessonApi`, `lesson_prompt.dart` and `AppConfig`.
- Two video players now exist (clip_import and lesson) until the Q10 refactor.
- `AppConfig.transcription*` names are now slightly misleading because lesson generation also uses them. This is tracked as Q9.
- The generic `UnauthorizedFailure` copy ("session expired") is imprecise for a bad API key. It is accepted for dev builds (spec A13).

## Alternatives considered
- **Groq `openai/gpt-oss-20b`:** cheaper and faster, but weaker at Chinese segmentation, pinyin and Vietnamese. Rejected for the default; it is one config change away.
- **Groq `qwen/qwen3.8-27b` (preview):** Chinese-native, but a preview model can be removed without notice. Rejected for the default; it can be reconsidered when it reaches production.
- **Another provider (OpenAI, Gemini, a Chinese-native API):** would add a second key, a second third party for the transcript and a second release blocker. Rejected by the user (spec Q1).
- **Several calls (segment, then translate, then pick vocabulary):** more latency, more cost and more partial-failure states. Rejected for one combined call.
- **Free-form JSON mode or prompt-only formatting:** weaker guarantees than strict `json_schema`, so more malformed responses. Rejected.
- **Local dictionary or pinyin library instead of an LLM:** no translation into natural Vietnamese and no notion of "worth learning". Rejected for this task.
- **Automatic retry with backoff:** repeats a paid call without user intent. Rejected.
- **Passing `ImportedClip` or `Transcript` entities as route `extra`:** would make `features/lesson` import other features. Rejected in favor of the `ClipLessonArgs` record.
- **Importing `ClipPreviewPlayer` from `features/clip_import`:** breaks feature isolation. Rejected for now; see Q10.
