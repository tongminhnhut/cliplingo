# core/

Code shared by **several** features. Anything only one feature uses stays in that feature.

- `cancellation/`: `CancellationSignal`, a pure-Dart cancel handle passed from Cubits to repositories (no `dio` in presentation).
- `config/`: `AppConfig` read from `--dart-define-from-file=config/<env>.json` (incl. the dev-only Groq transcription settings, ADR-0003).
- `error/`: `Result<T>` (`Ok`/`Err`), sealed `Failure`, and `failure.toMessage(l10n)`. Add new failures in `failure.dart` **and** `failure_message.dart` (the exhaustive switch enforces it).
- `network/`: `buildDio(AppConfig)` (no auth interceptor; keys are attached per request) and `mapDioException` (generic status → `Failure`).
- `l10n/`: `context.l10n` extension. It re-exports the generated `AppLocalizations`.
- `theme/`: `AppTheme` (Material 3) and the `Spacing` scale.
- `widgets/`: shared widgets (`ErrorView`, `EmptyView`, `LoadingView`).

Not here yet: `storage/` (secure storage), until a feature needs it.
