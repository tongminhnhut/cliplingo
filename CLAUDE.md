# Project: ClipLingo (Flutter)

> Working name — rename freely later (app id, title, etc. are easy to change).

## Stack
- Flutter 3.41.4 stable, Dart 3 (sealed classes, patterns, records)
- State management: **flutter_bloc — Cubit + State** (no Bloc events unless a flow truly needs event transformers)
- State classes: `Equatable` + `copyWith` (or sealed subclasses for simple screens)
- DI: `get_it`
- Networking: `dio` + `json_serializable`
- Navigation: `go_router`
- Localization: `flutter gen-l10n` (ARB files in `lib/l10n/arb/`)
- Secure storage: `flutter_secure_storage`
- Tests: `flutter_test`, `bloc_test`, `mocktail`
- Lints: `very_good_analysis`
- Platforms: Android, iOS
- Flavors / env: single `dev` env via `--dart-define-from-file=config/dev.json` (add staging/prod later if needed)

## Commands (agents run these to verify their work)
- Install: `flutter pub get`
- Code generation: `dart run build_runner build --delete-conflicting-outputs`
- Format check: `dart format --set-exit-if-changed lib test`
- Analyze: `flutter analyze`
- All tests: `flutter test`
- One test file: `flutter test test/features/<feature>/.../<name>_test.dart`
- Coverage: `flutter test --coverage` (report in `coverage/lcov.info`)
- Run: `flutter run --dart-define-from-file=config/dev.json`
- Build check: `flutter build apk --debug --dart-define-from-file=config/dev.json`

## Git
- Default branch: `main`
- Branch naming: `feature/<TASK-ID>-short-slug`, `fix/<TASK-ID>-short-slug`
- Commits: Conventional Commits (`feat:`, `fix:`, `refactor:`, `test:`, `chore:`)
- Remote host: GitHub (gh CLI)
- Generated files (`*.g.dart`): not committed (regenerated via `build_runner`; this project does not use `freezed`)

## Development pipeline
`task-analyst` → `architect` (only for new apps/feature modules) → `api-developer` (data layer) → `logic-developer` (Cubit + State) → `ui-developer` (pages + widgets) → `test-engineer` → `code-reviewer` → `pr-creator`

- Run the whole pipeline with `/dev-workflow <task>`.
- Task artifacts live in `docs/tasks/<TASK-ID>/` (`spec.md`, `plan.md`, `review.md`).
- Architecture decisions live in `docs/adr/`.

## Communication
- Talk to the user in Vietnamese.
- Write code, comments, commit messages and PR/MR descriptions in English.
