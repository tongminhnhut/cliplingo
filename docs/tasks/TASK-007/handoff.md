# Handoff — TASK-007

## 1. api-developer — 2026-12-06 14:00
**Status:** DONE
**Plan items:** #1, #2, #3

**Files changed:**
- `lib/features/lesson/data/datasources/lesson_prompt.dart` — added prompt point 6 (sceneTransform instructions, FR2) and `sceneTransform: {'type': 'string'}` to `kLessonJsonSchema.properties`/`required` (FR1)
- `lib/features/lesson/data/models/clip_lesson_dto.dart` (+ `.g.dart`, regenerated) — new nullable `sceneTransform` field on `ClipLessonDto`; `toEntity()` trims it and defaults to `''` (FR3)
- `lib/features/lesson/domain/entities/clip_lesson.dart` — new `sceneTransform` field (default `''`) and `hasSceneTransform` getter on `ClipLesson`, added to `props` (FR4)
- `lib/features/lesson/domain/entities/saved_lesson.dart` — new nullable `sceneTransform` field on `SavedLesson`, added to `props` (FR5)
- `lib/features/lesson/data/repositories/saved_lesson_repository_impl.dart` — `_load` reads `clip.sceneTransform` into both `SavedLesson.sceneTransform` and `ClipLesson.sceneTransform` (`?? ''`); `_save` writes `Value(lesson.sceneTransform)` when `hasSceneTransform`, else `Value.absent()` (stored as `NULL`, same as "absent" per FR7)
- `lib/core/database/tables.dart` — `SavedClips` gains nullable `TextColumn sceneTransform`
- `lib/core/database/app_database.dart` — `schemaVersion` bumped 1 → 2; `migration.onUpgrade` now uses the generated `stepByStep(from1To2: (m, schema) => m.addColumn(schema.savedClips, schema.savedClips.sceneTransform))`
- `lib/core/database/schema_versions.dart` (new, generated) — output of `dart run drift_dev schema steps drift_schemas/ lib/core/database/schema_versions.dart`; exposes `Schema2`, `migrationSteps`, `stepByStep`. **Do not hand-edit**; regenerate the same way if the schema changes again.
- `drift_schemas/drift_schema_v2.json` (new, generated via `dart run drift_dev schema dump`)
- `lib/core/database/app_database.g.dart`, `lib/features/lesson/data/models/clip_lesson_dto.g.dart` — regenerated via `dart run build_runner build --delete-conflicting-outputs`

`lesson_repository_impl.dart` needed **no change**: `ClipLessonDto.toEntity(segments)` already carries `sceneTransform` into the returned `ClipLesson`, and the existing `LessonFormatException`/schema-violation path already covers a missing/malformed `sceneTransform` (it is `required` in `strict: true`), matching AC3 with no new failure branch. `lib/app/di.dart` needed no change: no new API/repository classes were introduced, only new fields on existing ones.

**Contracts for the next agent (logic-developer):**
```dart
// domain/entities/clip_lesson.dart
final class ClipLesson extends Equatable {
  const ClipLesson({
    required this.lines,
    required this.vocabulary,
    this.sceneTransform = '',
  });
  final List<LessonLine> lines;
  final List<VocabEntry> vocabulary;
  final String sceneTransform; // '' = absent/blank after cleaning (FR3, FR7)
  bool get hasSceneTransform => sceneTransform.isNotEmpty;
  int get alignedCount;
  bool get hasVocabulary;
}

// domain/entities/saved_lesson.dart
final class SavedLesson extends Equatable {
  const SavedLesson({
    required this.id,
    required this.fingerprint,
    required this.displayName,
    required this.videoPath,
    required this.lesson,
    required this.createdAt,
    this.sceneTransform, // nullable
  });
  final String? sceneTransform; // null = predates TASK-007 or was blank (FR7, AC4)
  // ...existing fields unchanged...
}

// domain/repositories/lesson_repository.dart — UNCHANGED signature:
Future<Result<ClipLesson>> generateLesson(
  List<TranscriptSegment> segments, {
  CancellationSignal? cancellation,
});

// domain/repositories/saved_lesson_repository.dart — UNCHANGED signature:
Future<Result<SavedLesson>> save({
  required String sourceClipPath,
  required String fingerprint,
  required String displayName,
  required ClipLesson lesson, // now carries sceneTransform through
});
```

The logic-developer should read `ClipLesson.sceneTransform` (always `''` when absent) on a fresh `ready` lesson, and `SavedLesson.sceneTransform ?? ''` when loading a saved lesson (matches plan.md's agreed `LessonState.sceneTransform: String` field, `''` meaning "no card").

**Checks:**
- `dart format --set-exit-if-changed lib test` → 0 changed (ran as `dart format lib test`, 112 files, 0 changed)
- `flutter analyze` → No issues found
- `flutter test` → All 102 tests passed (no new tests added, per Q5/plan item 6 dropped)

**Notes for next agent:**
- The generated `lib/core/database/schema_versions.dart` is build_runner/drift_dev output, not hand-written — if you ever touch `tables.dart` again, re-run both `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/` and `dart run drift_dev schema steps drift_schemas/ lib/core/database/schema_versions.dart`, in that order, before `build_runner build`.
- No `AC6` migration test exists (Q5: no new tests). A manual check against a real pre-upgrade (schema v1) DB file is still recommended before merge (plan.md item 7 — manual verification, not part of this handoff).
- `lesson_state.dart`/`lesson_cubit.dart` and the UI card are untouched; this agent only did the data layer (plan items #1-#3). No Cubits or widgets were touched, per role boundary.

**Blockers / questions:** none.

## 2. logic-developer — 2026-12-06 15:00
**Status:** DONE
**Plan items:** #4

**Files changed:**
- `lib/features/lesson/presentation/cubit/lesson_state.dart` — new `sceneTransform` field (`String`, default `''`) on `LessonState`; added to `copyWith` and `props`; doc comment notes it is set only in `LessonStatus.ready` and empty means the card is not shown (FR7, AC2, AC4)
- `lib/features/lesson/presentation/cubit/lesson_cubit.dart` — `_showSaved` now carries `saved.sceneTransform ?? ''` into state (AC4, AC5); `_runPipeline`'s initial `transcribing` emit now resets `sceneTransform: ''` alongside `lines`/`vocabulary` (so a full retry does not keep a stale caption, matching existing reset pattern); `_runLesson`'s `ready` emit now carries `lesson.sceneTransform` (AC1, AC2 — DTO/entity already normalize blank to `''` per api-developer's work)

No new public method was added, per the agreed contract — `sceneTransform` only rides along existing state transitions. The `lessonFailure` retry path (`retry()`) needed no change: on that path `sceneTransform` is never set to a non-empty value before `ready`, so it stays `''` until `_runLesson` succeeds.

**Contracts for the next agent (ui-developer):**
```dart
// presentation/cubit/lesson_state.dart
final class LessonState extends Equatable {
  // ...existing fields unchanged...
  final String sceneTransform; // '' => do not render LessonSceneTransformCard (FR7)
}
```
Read `state.sceneTransform` only meaningfully once `state.status == LessonStatus.ready` (it is `''` in every other status). Build `LessonSceneTransformCard` only when `state.sceneTransform.isNotEmpty`, per plan.md's agreed widget contract (`LessonSceneTransformCard({required this.text})`).

**Checks:**
- `dart format lib test` → 112 files, 0 changed
- `flutter analyze` → No issues found
- `flutter test` → All 102 tests passed (no new tests added, per Q5/plan item 6 dropped; existing suite required no reference fixes)

**Notes for next agent:** None of the existing tests reference `LessonState.sceneTransform` or construct `LessonState`/`SavedLesson` in a way the new field broke — all defaults kick in cleanly. UI work (item 5) is unblocked.

**Blockers / questions:** none.

## 3. ui-developer — 2026-12-06 16:00
**Status:** DONE
**Plan items:** #5

**Files changed:**
- `lib/features/lesson/presentation/widgets/lesson_scene_transform_card.dart` (new) — `LessonSceneTransformCard({required this.text})`, a `GlassCard` (no blur) with the ARB-localized title and the caption body styled italic to read as commentary, not fact (FR6). The caller is responsible for not building it when `text` is empty; the widget itself never renders an empty/placeholder state (FR7).
- `lib/features/lesson/presentation/pages/lesson_page.dart` — `LessonView.build` now has a `BlocSelector<LessonCubit, LessonState, String>` (selecting `state.sceneTransform`) between the video (`_LessonVideo`) and the `Expanded` phase area (`BlocBuilder` → `LessonScriptView`); builds `SizedBox.shrink()` when empty, else `LessonSceneTransformCard(text: sceneTransform)`. This matches plan.md's placement note ("insert it in `lesson_page.dart` between the video and `lesson_script_view.dart`"), i.e. above the script area as a whole (video → [scene transform card] → script/vocab), not inside `lesson_script_view.dart` itself.
- `lib/l10n/arb/app_en.arb`, `lib/l10n/arb/app_vi.arb` — new key `lessonSceneTransformTitle` ("A different take on this scene" / "Một góc nhìn khác", FR8). Regenerated `lib/l10n/gen/app_localizations*.dart` via `flutter gen-l10n` (uses the project's `l10n.yaml`, not CLI args).

**Design:** No Figma/mock-up exists for this card (spec Q4, non-blocking). Followed the existing `LessonVocabSection` pattern (same `GlassCard`, title + divider + body) for visual consistency, with the body in `fontStyle: FontStyle.italic` to visually distinguish "commentary" from the factual script below it, per FR6's intent. Title wording and exact placement are a working default, open to PO/reviewer feedback per spec Q4.

**Checks:**
- `flutter gen-l10n` → regenerated `app_localizations*.dart`, new key present in all three (base + en + vi)
- `dart format lib test` → 113 files, 0 changed
- `flutter analyze` → No issues found
- `flutter test` → All 102 tests passed (no new tests added, per Q5/plan item 6 dropped; existing suite required no reference fixes — no test constructs `LessonPage`/`LessonView` in a way the new selector widget broke)

**Notes for next agent (manual verification, plan item #7):** The card only ever shows when `state.sceneTransform.isNotEmpty`, which per logic-developer's entry is only true once `status == ready` with a non-blank model/saved value — covers AC1 (shown), AC2/AC3 (blank/missing → not shown, no card), AC4 (saved pre-task lesson → `null` → cubit maps to `''` → not shown). No manual check was done here for text-scale 2.0/landscape layout, real-clip tone (R3), or the v1→v2 migration against a real DB file — those remain plan item #7's job, assigned to "principal developer / ui-developer" but out of scope for this item (#5) as scoped by the orchestrator.

**Blockers / questions:** none.
