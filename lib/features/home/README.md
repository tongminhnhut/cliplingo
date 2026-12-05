# features/home/

The start screen (TASK-005): words the learner met in lessons, grouped by day (newest first), with a pinned "Choose a clip" button that pushes the Import route with auto-pick.

- `domain/entities/`: `LearnedWord` and `LearnedWordsDay`. Pure Dart + `equatable`. Home's own entities; it never imports `features/lesson`.
- `presentation/pages/`: `HomePage` (route `/`) and `HomeView({days, onChooseClip})`. `HomeView` is a pure renderer of the list it is given.
- `presentation/widgets/`: Home-only widgets (empty state, day section, word tile, choose-clip bar).

No data source yet (TASK-005 FR7): `HomePage` passes `days: const []`, so Home always shows its empty state and never shows sample data. TASK-006 adds `domain/repositories/` (`LearnedWordsRepository`), `data/` (local DB) and a `HomeCubit` that feeds `HomeView.days`, without changing `HomeView`'s API.

Decisions: `docs/adr/0006-design-system-glass-and-palette.md`.
