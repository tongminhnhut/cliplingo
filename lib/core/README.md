# core/

Code shared by **several** features. Anything only one feature uses stays in that feature.

- `cancellation/`: `CancellationSignal`, a pure-Dart cancel handle passed from Cubits to repositories (no `dio` in presentation).
- `database/`: `AppDatabase` (drift, schema v1 in `tables.dart`: `SavedClips`, `LessonLines`, `VocabEntries`), shared by `lesson` (writes and reads saved lessons) and `home` (watches history). It opens lazily in the app support directory, and the generated `app_database.g.dart` is not committed. Each feature maps rows in its own `data/` layer; never expose drift types outside `data/`. On a schema change, bump `schemaVersion`, add a `stepByStep` migration and re-run `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/`. Decisions: ADR-0008.
- `config/`: `AppConfig` read from `--dart-define-from-file=config/<env>.json` (incl. the dev-only Groq transcription settings, ADR-0003).
- `error/`: `Result<T>` (`Ok`/`Err`), sealed `Failure`, and `failure.toMessage(l10n)`. Add new failures in `failure.dart` **and** `failure_message.dart` (the exhaustive switch enforces it).
- `network/`: `buildDio(AppConfig)` (no auth interceptor; keys are attached per request) and `mapDioException` (generic status → `Failure`).
- `l10n/`: `context.l10n` extension. It re-exports the generated `AppLocalizations`.
- `theme/`: `AppTheme` (Material 3, explicit warm `ColorScheme`, no seed), `AppPalette*` raw colors (read only by the theme), `GlassTokens` (`ThemeExtension`, read with `Theme.of(context).glass`), and the `Spacing` / `Radii` scales. Palette, contrast ratios and glass rules: ADR-0006.
- `widgets/`: shared widgets (`ErrorView`, `EmptyView`, `LoadingView`, `StateIconBadge`).
  - `widgets/glass/`: `GlassBackground` (screen gradient + `BackdropGroup`), `GlassSurface` (blurred; at most ~3 per screen), `GlassCard` (no blur; lists), `GlassBottomBar` (pinned, safe-area aware), and the `GlassFill` building block. All fall back to opaque under high contrast.
  - `widgets/video/`: video widgets shared by `clip_import` and `lesson` (16:9 frame, seek buttons, double-tap seek, seek clamp). Added by TASK-005 plan item #4.

Not here yet: `storage/` (secure storage), until a feature needs it.
