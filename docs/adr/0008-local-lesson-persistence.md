# ADR-0008: Local lesson persistence (drift, fingerprint key, private video copies)

- **Date:** 2026-12-06
- **Status:** Accepted
- **Task:** TASK-006 (plan items #1, #6, #7)

## Context
Until TASK-006 a lesson existed only in the `LessonCubit` of the open screen. Leaving the screen lost it, and Home (TASK-005) always showed its empty state, because persistence was deferred (TASK-005 spec Q1, ADR-0006 §10). TASK-006 FR10–FR19 require:
- every lesson that reaches `ready` to be saved with its lines, vocabulary and a copy of the video;
- Home to list saved lessons by local day and update live (FR19);
- a saved lesson to reopen offline;
- re-importing the same clip to reuse its saved lesson (FR12).

Constraints:
- `file_picker` copies media to a cache path that changes on every pick (ADR-0002), so the path cannot identify a clip.
- The iOS container path changes between installs and updates (risk R8).
- `home` must not import `features/lesson` (ADR-0006, NFR7).
- `configureDependencies` runs in `di_test.dart` with no platform channels, so nothing may open eagerly (risk R5).
- No automated tests are added in this task (Q11).

## Decision
1. **drift on SQLite.** The database is `AppDatabase` in `lib/core/database/` (`app_database.dart`, `tables.dart`, generated `app_database.g.dart`). It is a lazy singleton in get_it.
   - The file is `cliplingo.sqlite` in `getApplicationSupportDirectory()`, opened through `drift_flutter`'s `driftDatabase`.
   - It is wrapped in `LazyDatabase`, so neither the platform channel nor the file is touched until the first query (R5).
   - `AppDatabase.forTesting(QueryExecutor)` is available for future in-memory tests.
   - SQLite itself is bundled by `sqlite3` 3.x through Dart build hooks. `sqlite3_flutter_libs` and `sqlcipher_flutter_libs` appear in `pubspec.lock` only as empty `+eol` shims pulled in by `drift_flutter`; they add nothing.
   - `drift` is pinned exactly to `2.34.0` to match `drift_dev 2.34.0`, the newest generator this dependency graph resolves.
2. **Schema v1** (`schemaVersion = 1`, `PRAGMA foreign_keys = ON` in `beforeOpen`):
   - `saved_clips`: `id` INTEGER PK autoincrement; `fingerprint` TEXT UNIQUE; `display_name`; `video_file` (relative path); `size_bytes`; `created_at` (UTC epoch ms).
   - `lesson_lines`: PK (`clip_id`, `line_index`); `start_ms`, `end_ms`, `hanzi`, `pinyin`, `translation`. Generated data class `StoredLessonLine`, which avoids a clash with the domain `LessonLine`.
   - `vocab_entries`: PK (`clip_id`, `position`); `word`, `pinyin`, `meaning`. Generated data class `StoredVocabEntry`.
   - Both child tables reference `saved_clips.id` with `ON DELETE CASCADE`.
   - The v1 schema is exported to `drift_schemas/drift_schema_v1.json` with `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/`. Re-export every new version, and write migrations with `stepByStep`.
3. **Clip identity (Q4 default, A4).** The fingerprint is a lower-case hex SHA-256 (`crypto`) over three parts:
   - the file length as an unsigned 64-bit big-endian integer;
   - the first 1 MiB;
   - the last 1 MiB.

   For files under 1 MiB each window covers the whole file. It runs in `Isolate.run` (`ClipFingerprinter`), so the cost is bounded no matter how big the clip is, and it does not depend on the picker's path.
4. **Private video copy (Q7 default, A7).**
   - `ClipFileStore.copyIn` copies the source into `clips/<fingerprint>.<ext>` under the application support directory. It copies into a `pending-*` staging directory first, then renames, so a half-copied file never looks like a playable video.
   - The DB stores the **relative** path only. `resolve` returns the absolute path, or `null` when the file is missing, which gives "Video unavailable" (FR17).
   - Copies are kept until uninstall; there is no delete UI in this task.
   - On iOS, `AppDelegate` marks `Application Support/clips/` with `isExcludedFromBackup` at launch, so videos of up to 200 MB each stay out of iCloud backups (risk R6). Q7 is still open with the PO, so this flag is the default and can be reversed by deleting that block.
5. **Transactional save (FR14, AC20).** `SavedLessonRepositoryImpl.save` runs these steps:
   1. It is idempotent per fingerprint: an existing row is returned as is.
   2. Concurrent saves of the same fingerprint share one in-flight future.
   3. It copies the video, then inserts the clip, the lines and the vocabulary in **one** transaction.
   4. Any error deletes the copied file and returns `Err(LocalStorageFailure())`.

   The Cubit calls `save` fire-and-forget after `ready`, so a failure is only logged.
6. **Feature isolation through `core/database`.** The lesson feature reads and writes through `SavedLessonRepository`. Home reads through its own `LessonHistoryRepository`: a drift `watch()` over `saved_clips LEFT OUTER JOIN vocab_entries`, grouped by local calendar day. The left join keeps lessons that have no vocabulary. Neither feature imports the other; both import only `core/database`.
7. **Failures.** `LocalStorageFailure` covers DB and file I/O errors (Home's `ErrorView`, AC24). `SavedLessonNotFoundFailure` covers an unknown `/lesson/:id`, which shows "This lesson is no longer available" with no retry (FR18, AC22).

## Consequences
- Home and the saved-lesson route work offline (NFR8), and Home refreshes itself through drift's change notifications (FR19).
- Storage grows by up to 200 MB per studied clip, with no automatic cleanup (NFR5). A delete action is a follow-up (Q7).
- Two clips with the same length, first MiB and last MiB collide and would share a lesson. This is accepted (Q4); a full-file hash would cost about 1–3 s for 200 MB.
- The DB is not encrypted (A9). It holds no secrets.
- Every later schema change needs a version bump, a migration and a new schema dump. Migration tests are not written in this task (Q11, risk R7).
- `drift`, `drift_flutter`, `path_provider`, `crypto` and dev `drift_dev` are new dependencies, and drift generates `app_database.g.dart`. Generated files are not committed, so `build_runner` must run after a fresh clone.

## Alternatives considered
- **`sqflite`:** a mature SQLite plugin, but it needs hand-written SQL and row mapping, plus manual change notifications for Home's live list.
- **`hive_ce`:** a key-value store. The lesson → lines and lesson → vocabulary relations, their ordering and the per-day join would all live in application code, and there are no transactions across boxes.
- **`isar`:** no longer maintained.
- **JSON files per lesson:** no atomic multi-record writes, and no query or watch for Home.
- **Path- or name-based cache key:** the picker path changes on every pick (ADR-0002), and different clips can share a name (AC17).
- **Referencing the picker's copy instead of copying the video:** the OS can purge iOS `tmp/` and Android `cache/`, and ADR-0002 plans to clear them.
