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
- Tests of this ticket's changes (default for agents and PRs): `node .claude/scripts/wf.mjs changed-tests --run`
- All tests (only when explicitly asked, slow): `flutter test`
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

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, use the graph before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. For a precise structural lookup, run a terse `file:line` command — `graphify def NAME`, `graphify callers NAME` / `graphify callees NAME` (add `--depth 3` for callers of callers), `graphify chain FROM TO`, `graphify importers FILE`, `graphify tests NAME`, or `graphify outline FILE`; `callers` already cross-checks with rg, so do not grep again to confirm. Use `graphify query "<question>"` for a broad question about how a feature spans files. Read raw files only for the lines these commands point to. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
