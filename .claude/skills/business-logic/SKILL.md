---
name: business-logic
description: How to write Cubits and States in this Flutter app — choosing a state shape, copyWith, status enums vs sealed states, async loading, pagination, forms and validation, streams, debouncing, error handling and edge cases. Use when creating or changing any Cubit, State, validator or use case.
---

# Business logic with Cubit + State

Rules are in `project-conventions` (Cubit rules, State rules). Full code in [cubit-templates.md](cubit-templates.md).

## 1. Choose the state shape
| Screen kind | State shape | Template |
|---|---|---|
| List / feed / data that is kept while refreshing or paginating | one `final class` + `status` enum + `copyWith` | `OrdersCubit` |
| Form (fields, validation, submit) | one `final class` with field values, field errors (enums), `FormStatus` | `LoginCubit` |
| Simple load-once detail | `sealed class` `Loading / Loaded / Error` | `OrderDetailCubit` |
| Value driven by a repository stream (badge, session) | primitive or small class, subscribe in constructor | `CartBadgeCubit` |
| Search-as-you-type | class with `query` + results, debounce with `Timer`, drop stale responses | `SearchCubit` |

Rule of thumb: if the UI must show old data while something new is loading (pull-to-refresh, load more, failed refresh), use the single class with `status`. Sealed states throw old data away.

## 2. Writing a Cubit — procedure
1. List the user intents from the spec → one public method each.
2. Define the State fields needed to render every UI state (loading, empty, error, success, partial states like `isLoadingMore`).
3. Write the State class: `const` constructor with defaults, `copyWith`, `props`, derived getters (`isEmpty`, `canSubmit`).
4. Write each method:
   - guard (already loading? invalid input? reached max?) → return early
   - `emit` the in-progress state (clear old failure)
   - `await` the repository
   - `if (isClosed) return;`
   - `switch (result)` on `Ok` / `Err` → `emit` final state
5. Override `close()` if you hold subscriptions, timers or `CancelToken`s.
6. Register in `app/di.dart` with `registerFactory` (or `registerFactoryParam` when it needs an id).

## 3. Side effects (navigation, snackbar, dialog)
The Cubit never performs them. It emits a state that describes the outcome, e.g. `status: FormStatus.success`, and the UI reacts in `BlocListener` with a precise `listenWhen` so it fires once per transition.

## 4. Validation
- Validators are pure functions in `domain/` returning an error enum or `null` (`EmailError.invalid`), never localized strings.
- Validate on change (to clear errors) and again on submit (to show all errors at once).

## 5. Use cases (optional)
Add `domain/usecases/<verb_noun>.dart` only when the same rule is needed by two or more Cubits, or the rule combines several repositories. Otherwise the Cubit calls the repository interface directly.

## 6. Edge-case checklist
- [ ] Empty result → distinct UI state
- [ ] Failure while data is already shown (refresh / load more) → keep data, show snackbar
- [ ] Double tap on submit / repeated `load()` → ignored
- [ ] Screen closed during a request → no emit after close
- [ ] Stale response (older search query arrives last) → dropped
- [ ] Last page shorter than limit → `hasReachedMax = true`
- [ ] Session expired (`UnauthorizedFailure`) → handled per spec (usually global logout)
- [ ] Offline at start → error state with retry
- [ ] Input trimmed; locale-aware number/date formatting stays in UI

## 7. Tests
Every public method gets `blocTest`s for success, each failure path and each guard. See the `unit-testing` skill.
