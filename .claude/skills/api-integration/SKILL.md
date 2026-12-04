---
name: api-integration
description: How to build the Flutter data layer — Dio data sources, json_serializable DTOs, DTO-to-entity mappers, repository implementations returning Result, error mapping, auth, pagination, cancellation and tests with mocktail. Use when adding or changing any API or data-layer code.
---

# API integration (Flutter data layer)

Core building blocks (`Result`, `Failure`, `mapDioException`, `buildDio`) are in the `app-architecture` skill's core-templates.

## 1. Contract first
- Find the source of truth: OpenAPI/Swagger, backend docs, or payload examples in `docs/tasks/<TASK-ID>/spec.md`.
- If it is missing or ambiguous, stop and report. Never guess field names, types or nullability.

## 2. Layers and files
| File | Responsibility | Depends on |
|---|---|---|
| `data/datasources/<feature>_api.dart` | HTTP calls with Dio, returns DTOs, may throw `DioException` | `Dio` |
| `data/models/<entity>_dto.dart` | Wire format + `toEntity()` | `json_annotation`, entity |
| `data/repositories/<feature>_repository_impl.dart` | try/catch, map DTO → entity, map errors → `Failure`, returns `Result<T>` | API, mapper |
| `domain/repositories/<feature>_repository.dart` | `abstract interface class` used by Cubits | entities only |

## 3. Templates
See [data-templates.md](data-templates.md) for the full Order example (entity, DTO, API, interface, impl).

## 4. DTO rules
- Fields nullable whenever the API can omit or null them; non-null only when the contract guarantees it.
- `@JsonKey(name: 'snake_case')` for renamed fields; `createToJson: false` for response-only DTOs.
- Enums from strings go through a safe parser with an `unknown` fallback — never crash on a new server value.
- Dates parsed with `DateTime.tryParse`; keep them UTC in entities and format in the UI.
- After changing DTOs run `dart run build_runner build --delete-conflicting-outputs`.

## 5. Repository rules
- Catch `DioException` → `mapDioException`; catch parse errors (`TypeError`, `FormatException`, `CheckedFromJsonException`) → `UnknownFailure` and log them.
- Never let exceptions reach the Cubit. Never return `null` to mean "error".
- Streams (`Stream<List<T>>`) for data other screens must observe (cart, session); Cubits subscribe and cancel in `close()`.

## 6. Client behaviour
- Timeouts set in `buildDio`.
- Retry only idempotent requests on network errors / 5xx / 429, with backoff and a cap.
- Auth token via interceptor; refresh once on 401, else clear session and surface `UnauthorizedFailure`.
- Pass a `CancelToken` for search-as-you-type and cancel the previous request.
- Pagination: API accepts `page`/`cursor` + `limit`; repository returns the page; the Cubit owns `hasReachedMax`.

## 7. Security
- Tokens only in `flutter_secure_storage`, never `SharedPreferences`.
- No base URLs, keys or secrets in Dart source; use `--dart-define-from-file`.
- No logging of headers, tokens or personal data (disable Dio `LogInterceptor` body logging outside dev).

## 8. Tests (mocktail)
- Mapper tests: full JSON, missing optional fields, unknown enum value, bad date.
- Repository tests: mock the API class; cover `Ok`, each `DioExceptionType` you map, and a parse error.
- Use JSON fixtures in `test/fixtures/<name>.json` loaded with a small helper.
