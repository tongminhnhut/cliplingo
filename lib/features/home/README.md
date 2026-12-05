# features/home/

The start screen (TASK-005, fed by real data in TASK-006). It shows saved lessons grouped by the local day they were saved, newest first. Each lesson shows its title and its "New words". A pinned "Choose a clip" button pushes the Import route with auto-pick. Tapping a lesson opens `/lesson/:id`.

- `domain/entities/`: `LearnedWord`, `StudiedLesson` and `LearnedWordsDay`. Pure Dart + `equatable`. Home's own entities; it never imports `features/lesson`.
- `domain/repositories/`: `LessonHistoryRepository.watchByDay()`, a live `Stream<Result<List<LearnedWordsDay>>>`.
- `data/repositories/`: `LessonHistoryRepositoryImpl`, a drift watch over the shared `core/database` (`saved_clips` left-joined with `vocab_entries`), grouped by local calendar day. Stream errors become `Err(LocalStorageFailure())`.
- `presentation/cubit/`: `HomeCubit` subscribes to the stream in `start()` and cancels it in `close()`.
- `presentation/pages/`: `HomePage` (route `/`) provides `HomeCubit` and renders `HomeView`.
- `presentation/widgets/`: Home-only widgets (empty state, day section, word tile, choose-clip bar).

Decisions: `docs/adr/0006-design-system-glass-and-palette.md`, `docs/adr/0008-local-lesson-persistence.md`.
