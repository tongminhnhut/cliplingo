# features/transcription/

Uploads one local clip to Groq's (OpenAI-compatible) Audio Transcriptions API and shows the raw transcript (TASK-002).

- `domain/`: `Transcript` and the `TranscriptionRepository` interface. Pure Dart + `equatable` (and `core/cancellation`, `core/error`).
- `data/`: `TranscriptionApi` (the only file that knows the wire contract and attaches the API key, per request), `TranscriptionResponseDto` (json_serializable, `toEntity()`), and `TranscriptionRepositoryImpl` (pre-checks: exists / mp4 / 25 MB; 413/415/400-format pre-mapping; `Result`, never throws).
- `presentation/`: `TranscriptCubit`/`TranscriptState` (no `dio`, no Flutter; cancels via `CancellationSignal` in `close()`), `TranscriptPage` + `TranscriptView`, and `widgets/`.

This feature takes a plain clip path. It never imports `features/clip_import`; `app/router.dart` converts the route `extra`.

Decisions: `docs/adr/0003-transcription-api-integration.md`.
