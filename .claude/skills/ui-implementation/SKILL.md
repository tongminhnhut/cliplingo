---
name: ui-implementation
description: How to build Flutter UI with Cubit here — Page/View split, BlocProvider, BlocBuilder with buildWhen, BlocSelector, BlocListener for navigation and snackbars, the four screen states, theme tokens, localization, accessibility, responsiveness and widget tests. Use when creating or changing screens or widgets, or turning a design into Flutter code.
---

# Flutter UI with Cubit

Full code in [page-templates.md](page-templates.md).

## 1. Before coding
1. Read the design (Figma link or screenshot in the spec). If a Figma tool is connected, take exact spacing, colours and typography from it.
2. Search `lib/core/widgets/` and `lib/core/theme/` — reuse before creating.
3. Read the Cubit's public methods and State fields. If the UI needs a value that does not exist, report it; do not compute business rules in widgets.

## 2. Page / View split
- `XPage` — route target. Creates the Cubit with `BlocProvider(create: (_) => getIt<XCubit>()..load())` and returns `const XView()`.
- `XView` — the UI. Reads the Cubit from context. Widget tests pump `XView` with a `MockCubit`.

## 3. Which bloc widget
| Need | Use |
|---|---|
| Rebuild on state | `BlocBuilder<XCubit, XState>` with `buildWhen` when only some fields matter |
| Rebuild on one field | `BlocSelector<XCubit, XState, T>` or `context.select((XCubit c) => c.state.field)` |
| One-time effect: navigate, snackbar, dialog | `BlocListener` with a precise `listenWhen` |
| Both | `BlocConsumer` |
| Call a method in a callback | `context.read<XCubit>().method()` — never `watch` in callbacks |
| Several listeners | `MultiBlocListener` |

Never call `context.read<XCubit>()` inside `build()` to get state, and never create a Cubit inside `build()` without `BlocProvider`.

## 4. Every screen renders four states
| State | Widget |
|---|---|
| Loading (no data yet) | `LoadingView` or skeleton |
| Empty | `EmptyView` with message + action |
| Error (no data) | `ErrorView` with `failure.toMessage(context.l10n)` + retry |
| Success | content; errors over existing data → snackbar via `BlocListener` |

Use Dart `switch` expressions on the status enum or sealed state so the compiler checks you covered every case.

## 5. Async gaps in widgets
After any `await` in a widget callback: `if (!context.mounted) return;` before using `context`.

## 6. Styling
- Colours from `Theme.of(context).colorScheme`, text from `Theme.of(context).textTheme`, custom tokens via `ThemeExtension`.
- Spacing constants from `core/theme/spacing.dart` (`Spacing.s8`, `Spacing.s16`). No raw hex colours or magic numbers.
- `const` constructors everywhere possible.

## 7. Localization
- Every visible string is an ARB key: `context.l10n.ordersEmptyTitle`. Add the key to every `app_*.arb`, then `flutter gen-l10n`.
- Use ARB placeholders and plurals (`{count, plural, =0{...} =1{...} other{...}}`), not string concatenation.
- Format dates and money with `intl` using the current locale.

## 8. Accessibility
- `IconButton` has `tooltip`; decorative images `excludeFromSemantics: true`; meaningful images get `semanticLabel`.
- Touch targets ≥ 48×48 dp. Contrast ≥ 4.5:1 for body text.
- Test with large text: `MediaQuery.textScalerOf` up to 2.0 must not overflow; prefer `Flexible`/`Wrap` over fixed heights.

## 9. Responsiveness & performance
- `LayoutBuilder` / `MediaQuery.sizeOf(context)` for breakpoints; `SafeArea` on screens.
- Long lists: `ListView.builder` / `SliverList`, item `key`s when items can reorder.
- Images: `cacheWidth`/`cacheHeight` for thumbnails; placeholders and error builders for network images.
- Keep `build()` pure and cheap: no I/O, no heavy computation, no object creation that could be `const`.
- Dispose every `TextEditingController`, `ScrollController`, `AnimationController`, `FocusNode` in `StatefulWidget.dispose()`.

## 10. Navigation
`go_router`: `context.go('/orders/$id')` / `context.push(...)`, performed in `BlocListener` or button callbacks — never from a Cubit.

## 11. Widget tests
For each View: one test per screen state (loading, empty, error, success) and one per primary interaction (tap → Cubit method called). See the `unit-testing` skill.
