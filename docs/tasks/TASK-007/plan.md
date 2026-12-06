# Plan — TASK-007

> Q1 resolved by the user: interpretation #1 (text-only transformative caption). Q5 resolved: no new automated tests — item 6 is dropped, same precedent as TASK-002–006.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | API | `lesson_prompt.dart`: add `sceneTransform` to `kLessonSystemPrompt` (FR2) and `kLessonJsonSchema` (required string). `clip_lesson_dto.dart`/`.g.dart`: new field + cleaning (trim, blank → `''`, FR3). `clip_lesson.dart`: new `sceneTransform` field + `hasSceneTransform` getter. `lesson_repository_impl.dart`: pass the field through; no new failure branch (AC3 reuses the existing schema-violation path) | api-developer | – | no | AC1, AC2, AC3, AC8 | DONE |
| 2 | API | Drift schema v2: `tables.dart` adds nullable `sceneTransform` TextColumn to `SavedClips`; `app_database.dart` bumps `schemaVersion` to 2 and adds a `stepByStep` migration `from1To2` (`addColumn`); regenerate `.g.dart`; update the schema dump (TASK-006 "local data contract" convention) | api-developer | – | yes (with 1) | AC4, AC6 | DONE |
| 3 | API | `saved_lesson.dart`: new nullable `sceneTransform` field. `saved_lesson_mapper.dart` + `saved_lesson_repository_impl.dart`: read/write the new column on save and on load | api-developer | 1, 2 | no | AC4, AC5 | DONE (mapping done directly in `saved_lesson_repository_impl.dart`; `saved_lesson_mapper.dart` only maps `LessonLine`/`VocabEntry`, no change needed there) |
| 4 | LOGIC | `lesson_state.dart`: new `sceneTransform` field (string, default `''`), populated only in `LessonStatus.ready`, cleared on retry/leave like the rest of the lesson fields. `lesson_cubit.dart`: carry the field from `ClipLesson`/`SavedLesson` into state; no new public method | logic-developer | 1, 3 | no | AC1, AC2, AC4, AC5 | DONE |
| 5 | UI | New `lesson_scene_transform_card.dart` (`GlassCard`, not rendered when `state.sceneTransform.isEmpty`, FR7). Insert it in `lesson_page.dart` between the video and `lesson_script_view.dart` (FR6). New ARB keys (card title) in `app_en.arb`/`app_vi.arb` (FR8). No overflow at text scale 2.0 (NFR4) | ui-developer | 4 (interface: `LessonState.sceneTransform`) | yes (against the state shape agreed in "Interfaces" below, once item 1's DTO/entity field name is fixed) | AC1, AC2, AC4, AC7 | DONE |
| 6 | — | **Dropped (Q5 resolved: no).** Would have been new unit/bloc tests. Reference fixes to existing tests (if any break) are done by whichever agent's change breaks them, same precedent as TASK-002–006 | – | – | – | – | DROPPED |
| 7 | — | Manual verification pass: run 2–3 real clips through the full pipeline, read the generated `sceneTransform` text for tone (R3 — does it actually reframe characters/setting, or does it just restate the scene?), verify the v1→v2 migration against an existing TASK-006 DB file, verify localization and text-scale 2.0 layout, screenshot for PO sign-off | principal developer / ui-developer | 1–5 | no | AC1, AC2, AC3, AC4, AC6, AC7 | PARTIAL |

**Item 7 result (iOS Simulator only, 2026-12-06):**
- **Migration safety — PASS.** Tested against the real TASK-006 database (pre-existing, `user_version=1`, 2 real saved clips including a genuine downloaded drama clip, not synthetic data). After relaunching on TASK-007: `user_version=2`, `scene_transform` column present (nullable), both original rows intact (fingerprint, display_name, size unchanged) with `scene_transform = NULL`. No crash, no data loss. (AC4, AC6 ✅)
- **Tone/quality — PASS (one clip).** Deleted the cached lesson for the `IMG_0065.MP4` TTS test clip (a simple "welcome to this Chinese-learning app" line) and regenerated it fresh: the AI reframed it as two café employees discussing a social-media engagement promotion ("Cà Phê & Hương Vị") — a genuine scene reframing (different setting, different characters, different situation), not a restatement of the original line. One data point, not 2-3 clips as the item asks — acceptable but limited (R3 risk partially addressed).
- **Not verified in this pass** (environment limits, consistent with prior tasks' disclosures): Android entirely (no device/emulator); text-scale 2.0 and localization of the new card specifically (not screenshotted); only 1 of the requested 2-3 clips checked for tone. A dedicated device/simulator pass is recommended before considering this fully done, same recommendation as TASK-004/005/006.
| 8 | DOCS | Write `docs/adr/0009-transformative-scene-caption.md` (interpretation #1 over #2/#3, non-legal-advice caveat per R1, schema v1→v2 migration) — missed during items 1–5, flagged MAJOR by code-reviewer round 1 | architect | 1–5 | no | — (R1 record) | DONE |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

## Interfaces agreed between layers
```dart
// domain/entities/clip_lesson.dart
final class ClipLesson {
  final List<LessonLine> lines;
  final List<VocabEntry> vocabulary;
  final String sceneTransform; // '' = absent/blank after cleaning (FR3, FR7)
  bool get hasSceneTransform => sceneTransform.isNotEmpty;
}

// domain/entities/saved_lesson.dart
final class SavedLesson {
  // ...existing fields...
  final String? sceneTransform; // null = predates this task or absent (FR5, FR7, AC4)
}

// presentation/cubit/lesson_state.dart
final class LessonState {
  // ...existing fields...
  final String sceneTransform; // '' => LessonSceneTransformCard renders nothing (FR7)
}

// presentation/widgets/lesson_scene_transform_card.dart
class LessonSceneTransformCard extends StatelessWidget {
  const LessonSceneTransformCard({required this.text});
  final String text; // caller skips building this widget entirely when text.isEmpty
}
```

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| Q1 unresolved: work starts on the wrong interpretation | Wasted implementation effort, possible rework of a different scope (#2/#3) | No item below starts before Q1 is answered by the user (see header note) |
| `sceneTransform` required in a `strict: true` schema (spec R2) | A model regression omitting the field fails the whole lesson, not just the caption | Manual pass (item 7) checks failure rate; follow-up to make the field optional in the schema if it rises |
| Drift migration corrupts or loses existing TASK-006 data (spec R4) | Users lose saved lessons on upgrade | Migration only adds a nullable column (`addColumn`, no data rewrite); manually test item 2 against a real pre-upgrade DB file before merge |
| Caption reads as a factual description instead of a transformative reframe (spec R3) | Defeats the stated purpose; possible inappropriate content | Explicit prompt instructions (item 1) + manual spot-check on real clips (item 7) |
| No design reference for the card (spec Q4) | ui-developer must guess title wording/placement | Default placement and copy in spec FR6/FR8; code-reviewer or PO can request changes without re-opening the spec |

## Verification
- Commands to run: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs` (DTO + drift codegen), `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test`.
- Manual checks (item 7): real-clip spot-check of caption tone/content; v1→v2 migration against an existing DB; localization in `vi`/`en`; text scale 2.0 in portrait/landscape; confirm no second network call was added (DevTools network / code review).
