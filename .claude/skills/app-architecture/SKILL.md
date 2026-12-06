---
name: app-architecture
description: How to scaffold a Flutter app or a new feature module with Cubit — folder tree, core foundations (Result, Failure, Dio client, DI with get_it, go_router, config, theme, l10n), packages, and ADRs. Use when creating an app, adding a feature module, or deciding where Dart code belongs.
---

# Flutter app architecture (Cubit)

Folder layout and rules are in the `project-conventions` skill. This skill is the procedure.

## A. New app — scaffold checklist
1. `flutter create --org <com.company> --platforms <android,ios> <app_name>` (skip if the app exists).
2. Add packages with `flutter pub add` so versions are current — never hand-write version numbers:
   - runtime: `flutter_bloc bloc equatable get_it dio json_annotation go_router flutter_secure_storage logger intl`
   - `flutter pub add flutter_localizations --sdk=flutter`
   - dev: `flutter pub add --dev build_runner json_serializable bloc_test mocktail <very_good_analysis|flutter_lints>`
3. Enable `generate: true` under `flutter:` in `pubspec.yaml`, add `l10n.yaml`, create `lib/l10n/arb/app_en.arb` (+ other locales).
4. Create the core files from [core-templates.md](core-templates.md): `result.dart`, `failure.dart`, `dio_error_mapper.dart`, `dio_client.dart`, `app_config.dart`, `di.dart`, `router.dart`, `app.dart`, `bootstrap.dart`, `main_<flavor>.dart`, `l10n.dart` extension, shared `ErrorView` / `EmptyView` / `LoadingView`.
5. Add `config/dev.json`, `config/staging.json`, `config/prod.json` (+ `config/example.json` committed; real prod values git-ignored).
6. Configure `analysis_options.yaml` with the chosen lint package; exclude `**/*.g.dart`, `**/*.freezed.dart`.
7. Add `test/helpers/pump_app.dart` (see the `unit-testing` skill).
8. Run: `flutter pub get` → `flutter gen-l10n` → `dart run build_runner build --delete-conflicting-outputs` → `flutter analyze` → tests of what you added only.
9. Write ADR `docs/adr/0001-flutter-architecture.md`.

## B. New feature module — checklist
Create `lib/features/<feature>/` with:
- [ ] `domain/entities/<entity>.dart` — Equatable entity
- [ ] `domain/repositories/<feature>_repository.dart` — `abstract interface class`
- [ ] `data/datasources/<feature>_api.dart` — Dio calls returning DTOs
- [ ] `data/models/<entity>_dto.dart` — json_serializable + `toEntity()` mapper
- [ ] `data/repositories/<feature>_repository_impl.dart` — returns `Result<T>`
- [ ] `presentation/cubit/<name>_cubit.dart` + `<name>_state.dart`
- [ ] `presentation/pages/<name>_page.dart` — Page provides the Cubit, View renders
- [ ] `presentation/widgets/`
- [ ] get_it registrations in `app/di.dart` (API & repository: lazy singleton; Cubit: factory)
- [ ] `GoRoute` entry in `app/router.dart`
- [ ] ARB keys in every locale
- [ ] Mirrored `test/features/<feature>/` folders with at least the Cubit and repository tests

The architect creates the skeleton (interfaces, empty methods with `UnimplementedError`, registrations, route). Feature agents fill it.

## ADR format
`docs/adr/NNNN-<slug>.md`: Title · Date · Status · Context · Decision · Consequences · Alternatives considered.

## Red flags
- Business logic inside widgets or `build()`
- Cubit importing `dio`, DTOs or `material.dart`
- Global singleton Cubits or Cubits stored in get_it as singletons
- `core/` turning into a dumping ground — anything used by one feature stays in that feature
- Features importing each other's `data/` or `presentation/` folders
