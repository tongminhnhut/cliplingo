---
name: unit-testing
description: How to test this Flutter app — bloc_test for Cubits, mocktail for repositories and APIs, mapper tests with JSON fixtures, widget tests with MockCubit and a pumpApp helper, determinism, coverage and file layout. Use when writing, fixing or reviewing tests.
---

# Testing Flutter + Cubit

Full code in [examples.md](examples.md).

## Layout
- Test files mirror `lib/`: `lib/features/orders/presentation/cubit/orders_cubit.dart` → `test/features/orders/presentation/cubit/orders_cubit_test.dart`.
- Shared helpers: `test/helpers/pump_app.dart`, `test/helpers/mocks.dart`, `test/helpers/fixtures.dart`, JSON in `test/fixtures/`.

## What to test, per layer
| Unit | Tool | Cases |
|---|---|---|
| Cubit | `blocTest` + mocktail repository | initial state; each public method: success, each failure, each guard (no-op → `expect: () => []`); emit order |
| Validators / use cases | plain `test` | every enum result + boundary values |
| DTO mappers | `test` + fixtures | full JSON, missing optional fields, unknown enum, bad date |
| Repository impl | `test` + mocktail API | `Ok`, each mapped `DioException` type, parse error → `UnknownFailure` |
| View | `testWidgets` + `MockCubit` | one per screen state; taps call the right Cubit method; listeners navigate / show snackbar |

## blocTest essentials
- `build:` creates the Cubit; `seed:` sets a starting state (e.g. already loaded page 1); `act:` calls the method; `expect:` lists **every** emitted state in order; `verify:` checks repository calls; `errors:` for thrown errors.
- Use `wait:` with a debounce Duration, or inject `Duration.zero` into the Cubit.
- States are `Equatable`, so `expect` compares by value — keep `props` complete or tests lie.
- A guard test asserts **no** emission: `expect: () => <OrdersState>[]` and `verifyNever(...)`.

## mocktail essentials
- `class MockOrderRepository extends Mock implements OrderRepository {}`
- Async stubs: `when(() => repo.getOrders(page: 1, limit: 20)).thenAnswer((_) async => ...)`.
- For custom types used with `any()`, call `registerFallbackValue(...)` in `setUpAll`.
- Give generic results an explicit type: `Ok<List<Order>>([order])`, `Err<List<Order>>(const NetworkFailure())`.

## Widget tests
- `class MockOrdersCubit extends MockCubit<OrdersState> implements OrdersCubit {}`
- Stub `state` with `when(() => cubit.state).thenReturn(...)`; drive listeners with `whenListen(cubit, Stream.fromIterable([...]), initialState: ...)`.
- Pump with `tester.pumpApp(BlocProvider<OrdersCubit>.value(value: cubit, child: const OrdersView()))` so localization and theme exist.
- Find widgets by `Key` or type, not by English text (tests must survive translation changes).

## Determinism
- No real network, time, randomness or platform channels. Inject `Duration`, clocks and ids.
- `pumpAndSettle` never with infinite animations (spinners) — use `pump()` instead.
- Tests pass in any order: create mocks in `setUp`, never share mutable state.

## Coverage
- `flutter test --coverage`; ignore generated files (`*.g.dart`, `*.freezed.dart`, `l10n/gen/`).
- Target: every branch of changed Cubits, validators, mappers and repositories. UI: states + main interactions.

## When a test reveals a bug
Keep the failing test, mark it `skip: 'BUG: <description>'`, and report it. Do not change production code unless that is your task.
