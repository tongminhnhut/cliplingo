# app/

App shell. Wires everything together; contains no feature logic.

- `bootstrap.dart`: entry point (`main.dart` calls it). Initializes bindings and DI, then runs `App`.
- `app.dart`: `MaterialApp.router` with theme, l10n delegates and supported locales (en, vi).
- `app_routes.dart`: `AppRoutes` path constants, the single source of truth for route paths. Leaf file: it must not import pages, features or `router.dart`, so pages can import it without a page <-> router cycle.
- `router.dart`: `createAppRouter()` (tests build their own), `appRouter`. Re-exports `app_routes.dart`. Routes: `/` Home, `/clip` Import (auto-pick), `/clip/lesson` Lesson. Navigation between them uses `push`, so back goes Lesson -> Import -> Home.
- `di.dart`: `getIt` + `configureDependencies(AppConfig)`. Data sources and repositories are lazy singletons, and Cubits are factories.

When you add a feature, add its registrations to `di.dart` (grouped under a `// --- features/<name> ---` comment) and its `GoRoute` to `router.dart`.
