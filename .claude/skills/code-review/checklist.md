# Review checklist — Flutter + Cubit

## Correctness
- [ ] Every acceptance criterion is implemented
- [ ] Null/empty/boundary inputs handled; no unchecked `!`
- [ ] Repository returns `Result`; no exception can reach a Cubit
- [ ] Date/time zone, locale, currency formatting correct (`intl`)

## Cubit & State
- [ ] Cubit has no `BuildContext`, `Navigator`, `ScaffoldMessenger`, `material.dart`, `dio` or DTO imports
- [ ] Dependencies injected through the constructor; no `getIt` inside the Cubit
- [ ] `if (isClosed) return;` after every `await` before `emit`
- [ ] Re-entry guarded (double tap, repeated load, loadMore at max)
- [ ] Subscriptions, timers, `CancelToken`s cancelled in `close()`
- [ ] State is immutable, `const` constructor, **complete** `props` (missing props = missed rebuilds and lying tests)
- [ ] `copyWith` can clear nullable fields (`T? Function()?`) where needed
- [ ] Lists replaced, never mutated (`[...old, ...new]`)
- [ ] Old data kept on refresh/loadMore failure when the spec requires it
- [ ] Stale async responses dropped (search, rapid filter changes)
- [ ] Cubit registered with `registerFactory` / `registerFactoryParam`, not as a singleton

## UI
- [ ] Page/View split; Cubit created only in `BlocProvider(create:)`
- [ ] `context.read` in callbacks, `select`/`BlocBuilder` for rebuilding — no `read` to get state inside `build`
- [ ] `buildWhen` / `BlocSelector` used for expensive or partial rebuilds
- [ ] Side effects only in `BlocListener` with a `listenWhen` that fires once per transition
- [ ] Loading / empty / error / success all rendered
- [ ] `if (!context.mounted) return;` after `await` in widget code
- [ ] Controllers and `FocusNode`s disposed; no `setState` after dispose
- [ ] No `Widget _buildX()` helper methods for non-trivial UI — extracted widgets with `const` constructors
- [ ] Strings from ARB in every locale; no concatenated sentences
- [ ] Colours/text/spacing from theme and tokens, no raw hex or magic numbers
- [ ] Accessibility: tooltips, semantic labels, 48dp targets, works at text scale 2.0
- [ ] Layout survives small phones, tablets, landscape, keyboard open (no overflow stripes)

## Performance
- [ ] `ListView.builder`/slivers for long lists; stable `ValueKey`s
- [ ] No heavy work, I/O or JSON parsing in `build()`; large JSON parsed with `compute`/isolate
- [ ] Thumbnails use `cacheWidth`/`cacheHeight`
- [ ] `const` widgets where possible; no rebuild of the whole screen for one field

## Data & security
- [ ] DTO nullability matches the API contract; unknown enum values handled
- [ ] Tokens in `flutter_secure_storage`, never `SharedPreferences`
- [ ] No secrets, base URLs or keys in Dart source; `--dart-define-from-file` used
- [ ] No logging of tokens, headers or personal data; `print` absent
- [ ] Deep links and WebViews validate input; no arbitrary URL loading
- [ ] New packages are maintained (pub.dev score, recent release) and justified

## Tests
- [ ] `blocTest` for each public Cubit method: success, failure, guard
- [ ] Repository and mapper tests with mocktail and fixtures
- [ ] Widget tests per screen state and main interaction, finding by `Key`/type
- [ ] No real network/time; no `pumpAndSettle` with infinite animations
- [ ] No assertion weakened or removed without reason

## Hygiene
- [ ] `dart format` clean, `flutter analyze` clean
- [ ] Generated files regenerated (and committed or ignored per `CLAUDE.md`)
- [ ] No commented-out code, debug flags or unrelated changes
- [ ] Commit messages follow Conventional Commits
