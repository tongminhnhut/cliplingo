---
name: project-conventions
description: Flutter coding conventions for this repository — folder layout, Cubit and State rules, naming, error handling with Result and Failure, DI, logging and the definition of done. Preloaded by every development subagent; read it before writing or reviewing Dart code here.
user-invocable: false
---

# Project conventions (Flutter + Cubit)

> Edit this file to match your team. Keep every rule checkable by a reviewer.

## Flutter SDK
If the project has `.fvmrc`, the Flutter version is pinned with FVM. A SessionStart hook puts `.fvm/flutter_sdk/bin` first on PATH, so `flutter` and `dart` in every command below are the pinned SDK. If `flutter --version` does not match `.fvmrc`, use `fvm flutter` / `fvm dart` instead. Never change the Flutter version or `.fvmrc` unless the task asks for it.

## Folder layout (feature-first)
```
lib/
├── app/                  # app.dart (MaterialApp.router), router.dart, di.dart, bootstrap.dart
├── core/
│   ├── config/           # AppConfig from --dart-define
│   ├── error/            # failure.dart, result.dart
│   ├── network/          # dio_client.dart, interceptors, dio_error_mapper.dart
│   ├── storage/          # secure storage wrapper
│   ├── theme/            # app_theme.dart, spacing, ThemeExtensions
│   ├── l10n/             # context.l10n extension
│   └── widgets/          # shared widgets: AppButton, ErrorView, EmptyView, LoadingView
├── features/<feature>/
│   ├── data/
│   │   ├── datasources/  # <feature>_api.dart (dio calls only)
│   │   ├── models/       # *_dto.dart + mappers to entities
│   │   └── repositories/ # <feature>_repository_impl.dart
│   ├── domain/
│   │   ├── entities/     # pure Dart, Equatable, no json
│   │   ├── repositories/ # abstract interface class <Feature>Repository
│   │   └── usecases/     # optional — only for logic shared by several cubits
│   └── presentation/
│       ├── cubit/        # <name>_cubit.dart + <name>_state.dart (part file)
│       ├── pages/        # <Name>Page (provides cubit) + <Name>View (UI)
│       └── widgets/
└── l10n/arb/             # app_en.arb, app_vi.arb
test/                     # mirrors lib/ exactly; helpers in test/helpers/
```

## Dependency rule
presentation → domain ← data. `domain/` imports only Dart and `equatable`. Cubits import domain only — never `dio`, DTOs or `*_repository_impl.dart`.

## Cubit rules
1. One Cubit per screen or flow. Cubits never call other Cubits; coordinate through repositories (streams) or `BlocListener` in the UI.
2. Dependencies come through the constructor (repository interfaces). No `getIt` calls inside a Cubit.
3. No `BuildContext`, `Navigator`, `ScaffoldMessenger` or `package:flutter/material.dart` in a Cubit. Side effects (navigate, snackbar, dialog) are expressed as state and performed by `BlocListener`.
4. Public methods are verbs: `load()`, `refresh()`, `loadMore()`, `submit()`, `emailChanged(String)`.
5. After every `await`, check `if (isClosed) return;` before `emit`.
6. Guard re-entry: ignore `load()` while already loading; ignore `submit()` while submitting.
7. Cancel `StreamSubscription`s, timers and debouncers in an overridden `close()`.
8. Register Cubits in get_it with `registerFactory`, never as singletons. Create them in `BlocProvider(create: ...)`.

## State rules
- Immutable: `final` fields, `const` constructor, `Equatable` with full `props`.
- Default pattern: one `final class XState` with a `status` enum + data fields + `copyWith`.
- Nullable fields that must be cleared take a `T? Function()?` in `copyWith`, so `failure: () => null` clears and omitting it keeps the value.
- Simple screens may use `sealed class XState` with `XInitial / XLoading / XLoaded / XError` and Dart `switch` in the UI.
- Lists in state are never mutated; always create a new list (`[...state.items, ...newItems]`).
- No `BuildContext`, controllers or widgets in state.

## Errors
- Repositories return `Future<Result<T>>` (`Ok<T>` / `Err<T>`) and never throw to the Cubit.
- `Failure` is a sealed class in `core/error/failure.dart`; `DioException` is mapped once in `core/network/dio_error_mapper.dart`.
- UI converts a `Failure` to text via `failure.toMessage(context.l10n)`; never shows raw server messages or exceptions.

## Naming
- Files `snake_case.dart`; classes `PascalCase`; private members `_camelCase`.
- `OrdersCubit` / `OrdersState` / `OrdersStatus` / `OrdersPage` / `OrdersView`.
- DTO `OrderDto`, entity `Order`, interface `OrderRepository`, impl `OrderRepositoryImpl`, data source `OrderApi`.
- Tests `<file_name>_test.dart` in the mirrored path.

## Style
- `const` constructors and widgets wherever possible.
- No `print`; use the project logger. Never log tokens or personal data.
- Avoid `!`; handle null explicitly. Avoid `dynamic` outside JSON parsing.
- Widgets over helper methods: extract `Widget _buildX()` into a `StatelessWidget` class.
- Max ~150 lines per widget file; extract sub-widgets into `widgets/`.

## Definition of done
- [ ] `dart format --set-exit-if-changed lib test` passes
- [ ] `flutter analyze` has no issues
- [ ] Code generation re-run if models changed
- [ ] Every new Cubit has `bloc_test` coverage of each public method (success + failure + guard)
- [ ] Every new repository/mapper has unit tests
- [ ] New strings exist in every ARB file
- [ ] tests of the changed code pass (`node .claude/scripts/wf.mjs changed-tests --run`; the whole suite only on request)
- [ ] Acceptance criteria in `docs/tasks/<TASK-ID>/spec.md` are met or listed as not done
