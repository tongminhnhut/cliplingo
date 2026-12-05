# core/

Code shared by **several** features. Anything only one feature uses stays in that feature.

- `config/`: `AppConfig` read from `--dart-define-from-file=config/<env>.json`.
- `error/`: `Result<T>` (`Ok`/`Err`), sealed `Failure`, and `failure.toMessage(l10n)`. Add new failures in `failure.dart` **and** `failure_message.dart` (the exhaustive switch enforces it).
- `l10n/`: `context.l10n` extension. It re-exports the generated `AppLocalizations`.
- `theme/`: `AppTheme` (Material 3) and the `Spacing` scale.
- `widgets/`: shared widgets (`ErrorView`, `EmptyView`, `LoadingView`) and the temporary `ComingSoonPage`.

Not here yet (deferred to the first API task, TASK-002): `network/` (Dio client, `dio_error_mapper.dart`) and `storage/` (secure storage).
