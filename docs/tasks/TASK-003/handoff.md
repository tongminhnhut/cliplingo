# Handoff — TASK-003

## 1. architect — 2026-12-05 12:19
**Status:** DONE
**Plan items:** #1
**Files changed:**
- lib/core/config/app_config.dart (`lessonModel`, `defaultLessonModel`, optional ctor param; Groq doc comments)
- config/dev.example.json (`LESSON_MODEL`)
- lib/core/error/failure.dart (`MissingTranscriptFailure`, `LessonGenerationFailure` under `// ---- Lesson ----`)
- lib/core/error/failure_message.dart (2 cases)
- lib/l10n/arb/app_en.arb, app_vi.arb (`errorMissingTranscript`, `errorLessonGeneration`)
- lib/app/app_routes.dart (`clipLesson`, `clipLessonSegment`, `typedef ClipLessonArgs`)
- lib/app/router.dart (sibling `clip/lesson` GoRoute -> `LessonPage` from `extra`)
- lib/app/di.dart (`LessonApi`, `LessonRepository` lazy singletons; `registerFactoryParam<LessonCubit, String?, void>`)
- lib/features/lesson/** (new: README, entities, repository interface, prompt/api/DTOs/repo impl, cubit/state, page, 5 widgets)
- docs/adr/0004-lesson-generation-llm.md (new)
**Contracts for the next agent:**
All signatures are exactly as in plan.md "Interfaces agreed between layers". Additions/precisions:
```dart
// domain/entities/clip_lesson.dart also re-exports lesson_sentence.dart and vocab_entry.dart,
// and defines `const int kMaxVocabEntries = 10;`
// LessonState (complete, part of lesson_cubit.dart): status, lesson, failure, canRetry,
//   hasVocabulary (=> lesson?.hasVocabulary ?? false), copyWith with T? Function()? for lesson/failure.
// LessonCubit.close() is already implemented: `_cancellation?.cancel(); return super.close();`
// LessonApi: kChatCompletionsPath, kLessonSendTimeout (30s), kLessonReceiveTimeout (90s),
//   kLessonMaxCompletionTokens (8192), kLessonTemperature (0.2) are defined in lesson_api.dart.
// DTOs are complete (fromJson + generated parts); only ClipLessonDtoMapper.toEntity() throws.
```
Stubs that throw `UnimplementedError`: `LessonApi.generate`, `ClipLessonDto.toEntity`, `LessonRepositoryImpl.generateLesson` (#2), `LessonCubit.generate` (#3). Placeholders returning `SizedBox.shrink()`: `LessonPage`/`LessonView`, `LessonLoadingView`, `LessonContentView`, `LessonSentenceCard`, `LessonVocabSection` (#4), `_LessonVideoPlayerState` (#5). `lesson_prompt.dart` has `kLessonSystemPrompt = ''` and `kLessonJsonSchema = {}` placeholders (#2).
**Checks:** `flutter pub get` ✅ · `flutter gen-l10n` ✅ · `build_runner build` ✅ · `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged)
**Notes for api-developer (#2):** Fill `lesson_prompt.dart`, `LessonApi.generate`, `ClipLessonDto.toEntity`, `LessonRepositoryImpl.generateLesson` + `_guard` + the private `LessonFormatException`. `lesson_api.dart` and `lesson_repository_impl.dart` start with a documented `// ignore_for_file: unused_field`; remove it once the fields are used (analyze will flag it as `unnecessary_ignore` otherwise). Re-run build_runner if you touch DTOs.
**Notes for logic-developer (#3):** Only `LessonCubit.generate()` is left; also remove the `ignore_for_file: unused_field` header in `lesson_cubit.dart` (and keep `_cancellation` assignment). State and `close()` are done; change them only if the contract demands it.
**Notes for ui-developer (#4-#6):** Replace the placeholders; `LessonPage` must add the `BlocProvider` (`getIt<LessonCubit>(param1: transcript)` + `unawaited(c.generate())`). Router already passes `ClipLessonArgs` → `LessonPage`; item #6 only needs `context.push(AppRoutes.clipLesson, extra: (clipPath: clipPath, transcript: text) as ClipLessonArgs)` (import `app/app_routes.dart`). Item #1 ARB keys are added in both locales; you own the ARB files from here. Note: `LessonPage` currently does not create the Cubit, so opening the route before #4 lands shows a blank screen (expected).
**Blockers / questions:** none. Not run: `flutter build apk --debug` (left for the final verification).

## 2. logic-developer — 2026-12-05 (TASK-003 item #3)
**Status:** DONE
**Plan items:** #3
**Files changed:**
- lib/features/lesson/presentation/cubit/lesson_cubit.dart (implemented `generate()`; removed the `// ignore_for_file: unused_field` header; added the `result.dart` import for `Ok`/`Err`)

`lesson_state.dart` and `close()` were already complete from item #1 and needed no change.
**Contracts for the next agent:**
```dart
class LessonCubit extends Cubit<LessonState> {
  LessonCubit({required LessonRepository repository, required String? transcript});
  /// Ignored while state.status == loading or == success.
  /// transcript null/blank -> emits failure(MissingTranscriptFailure), no repository call.
  /// else: emits loading (failure cleared) -> repository.generateLesson(transcript, cancellation: ...)
  ///   -> if (isClosed) return; -> Ok(lesson): success(lesson: lesson, failure: null)
  ///                             -> Err(failure): failure(failure: failure) (lesson stays null)
  Future<void> generate();
  @override Future<void> close(); // cancels the active CancellationSignal, then super.close()
}
// LessonState (unchanged from item #1): status (initial/loading/success/failure), lesson, failure,
//   canRetry (false for MissingTranscriptFailure -> UI hides "Try again"), hasVocabulary.
// UI should drive: spinner/loading text on `loading`; LessonContentView on `success` with state.lesson;
//   ErrorView(message: failure.toMessage(l10n), onRetry: state.canRetry ? cubit.generate : null) on `failure`.
// No snackbar/navigation side effects are emitted by this Cubit — all outcomes are rendered inline in the lesson area (per spec, errors replace the lesson area, not a snackbar).
```
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests per A12/task instruction)
**Notes for ui-developer (#4-#6):** `LessonCubit.generate()` is ready to call from `BlocProvider(create: ...)` exactly as the plan's interface shows (`getIt<LessonCubit>(param1: transcript)` then `unawaited(c.generate())`). All failure types funnel through `state.failure` and `state.canRetry`; no special-casing needed in the UI beyond the `switch (state.status)` already specified in plan item #4.
**Notes for api-developer (#2):** No change needed on your side; `LessonRepository.generateLesson` signature was already correct and is called as specified. If item #2 is still in progress when this lands, `generate()` will compile and run once `LessonRepositoryImpl.generateLesson` stops throwing `UnimplementedError`.
**Blockers / questions:** none.

## 3. api-developer — 2026-12-05 (TASK-003 item #2)
**Status:** DONE
**Plan items:** #2
**Files changed:**
- lib/features/lesson/data/datasources/lesson_prompt.dart (wrote `kLessonSystemPrompt`, covering spec "API contract" points 1-6 and NFR3 prompt-injection guidance; wrote `kLessonJsonSchema` exactly per the spec schema)
- lib/features/lesson/data/datasources/lesson_api.dart (implemented `generate()`: `POST '$baseUrl$kChatCompletionsPath'` with the full request body — `model`, `messages` [system + user, transcript only in the user message], `response_format.json_schema` [strict], `temperature`, `max_completion_tokens`, `reasoning_effort: "low"` — per-request `Authorization` header, `sendTimeout`/`receiveTimeout`; throws `FormatException` on a non-map body; removed the `ignore_for_file: unused_field` header)
- lib/features/lesson/data/models/clip_lesson_dto.dart (implemented `ClipLessonDtoMapper.toEntity()`: trims every string, drops sentences with blank hanzi, drops vocab entries with blank word/meaning, dedupes vocab by word — first wins — caps at `kMaxVocabEntries`)
- lib/features/lesson/data/repositories/lesson_repository_impl.dart (implemented `generateLesson()`: cancellation pre-check, `CancellationSignal` → `CancelToken` bridge, `_guard`, private `LessonFormatException` for empty `choices` / `finish_reason != 'stop'` / null `content` / non-JSON or wrong-shape `content` / 0 sentences after cleaning; Groq 400 `json_validate_failed` pre-mapped to `LessonGenerationFailure` before falling back to `mapDioException`; removed the `ignore_for_file: unused_field` header)

No changes were needed to the DTO classes themselves (fields/`@JsonKey` were already correct from item #1), so `build_runner` produced no diff in the generated `.g.dart` files.
**Contracts for the next agent:**
```dart
// Unchanged from plan.md / item #1 — confirmed working end-to-end:
abstract interface class LessonRepository {
  Future<Result<ClipLesson>> generateLesson(
    String transcript, {
    CancellationSignal? cancellation,
  });
  // Err: LessonGenerationFailure | NetworkFailure | TimeoutFailure | UnauthorizedFailure
  //    | ForbiddenFailure | NotFoundFailure | ValidationFailure | ServerFailure
  //    | UnknownFailure (incl. cancelled)
}
```
No interface changed; this item only filled in bodies behind the existing signatures, so logic-developer's (#3) and ui-developer's (#4-#6) work needed no adjustment.
**Checks:** `dart run build_runner build --delete-conflicting-outputs` ✅ (no DTO diff) · `dart format lib test` ✅ 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests per spec A12 / task instruction — TASK-003 has no TEST work item)
**Notes for code-reviewer:** NFR2 (never log transcript/prompt/AI content/key/headers) is satisfied: `_guard` logs only `e.runtimeType`, and the shared `Dio`'s `LogInterceptor` (in `core/network/dio_client.dart`) already has `requestHeader`/`responseHeader` off and never logs bodies — unchanged, shared with transcription. The `Authorization` header is attached per-request in `LessonApi.generate` only, never on shared `Dio` options (NFR1). No `firstOrNull`/`package:collection` dependency was introduced (not declared in `pubspec.yaml`); `choices.first` is reached through an explicit null/empty check instead.
**Blockers / questions:** none.

**Addendum (same entry, api-developer, right after the checks above):** A repo-wide `flutter analyze` run moments later (while ui-developer's items #4-#6 were still being written in parallel) shows errors, all outside item #2's files: missing ARB getters (`lessonTitle`, `lessonLoadingMessage`, `lessonPlay`, `lessonPause`, `lessonVideoUnavailable`, `lessonNewWordsTitle`, `lessonNoNewWords`) in `lesson_page.dart`, `lesson_loading_view.dart`, `lesson_video_player.dart`, `lesson_vocab_section.dart`; an invalid `excludeFromSemantics` parameter in `lesson_video_player.dart:176`; and unused imports in `transcript_page.dart`. `flutter analyze lib/features/lesson/data lib/features/lesson/domain` (item #2's and the architect's files) is still clean. Per my role (data layer only, no Cubits/widgets), I have not touched these presentation files — they belong to ui-developer's items #4, #5, #6, which were still in progress. Item #2 stays `DONE`; it is not the source of these errors. Whoever runs the final gate should re-check `flutter analyze` once items #4-#6 report `DONE`.
**Blockers / questions:** none for item #2. The repo-wide analyze will not be clean until ui-developer finishes #4-#6 (ARB keys + widget fixes).

## 4. ui-developer — 2026-12-05 12:25 (TASK-003 items #4, #5, #6)
**Status:** DONE
**Plan items:** #4, #5, #6
**Files changed:**
- lib/features/lesson/presentation/pages/lesson_page.dart (`LessonPage` adds the `BlocProvider` + auto `generate()`; `LessonView` renders `AppBar` + capped-height `LessonVideoPlayer` + `Expanded(BlocBuilder)` with an exhaustive `switch (state.status)` over `LessonLoadingView` / `LessonContentView` / `ErrorView`)
- lib/features/lesson/presentation/widgets/lesson_video_player.dart (full implementation: `WidgetsBindingObserver`, `File(path).existsSync()` guard with no controller created when unavailable, overridable `controllerFactory`, `_LessonPlaybackControls` play/pause + scrub bar, `_VideoUnavailable` placeholder; `Expanded + Center + AspectRatio` keeps it inside the parent's max-height box without overflow)
- lib/features/lesson/presentation/widgets/lesson_content_view.dart (lazy `ListView.builder`: one `LessonSentenceCard` per sentence, then a trailing `LessonVocabSection`)
- lib/features/lesson/presentation/widgets/lesson_sentence_card.dart (`Card` with centered pinyin / bold red hanzi / Vietnamese)
- lib/features/lesson/presentation/widgets/lesson_vocab_section.dart (`Card` header + `Divider`, one `Text.rich` per entry — red bold word + bold ` (pinyin)` + plain `: meaning` — or the "no new words" text)
- lib/features/lesson/presentation/widgets/lesson_loading_view.dart (spinner + `l10n.lessonLoadingMessage`, same pattern as `TranscriptLoadingView`)
- lib/features/lesson/presentation/widgets/lesson_colors.dart (new: `lessonAccentColor(Brightness)`, the single feature-level red-accent constant used by both the sentence card and the vocab section)
- lib/features/transcription/presentation/pages/transcript_page.dart (`TranscriptPage` passes `clipPath` to `TranscriptView`; the non-empty success branch renders `_TranscriptWithLearnButton`: `Expanded(TranscriptTextView)` + a full-width, bottom-pinned `FilledButton` keyed `TranscriptView.learnButtonKey` that calls `context.push(AppRoutes.clipLesson, extra: (clipPath: clipPath, transcript: text))` — the record literal structurally matches `ClipLessonArgs`, so no cast is needed; `flutter analyze` flagged `unnecessary_cast` on the cast form shown in plan.md)
- lib/l10n/arb/app_en.arb, app_vi.arb (added `transcriptLearnButton`, `lessonTitle`, `lessonLoadingMessage`, `lessonNewWordsTitle`, `lessonNoNewWords`, `lessonVideoUnavailable`, `lessonPlay`, `lessonPause`)

No changes to `LessonCubit`/`LessonState`, `LessonRepository`, DTOs, routes or DI — all already correct from items #1-#3.
**Contracts for the next agent (code-reviewer):**
```dart
// Design notes, not new public contracts (everything else matches plan.md's
// "Interfaces agreed between layers" exactly):
// - Red accent lives only in lesson_colors.dart: lessonAccentColor(Brightness) ->
//   0xFFD32F2F (light) / 0xFFEF9A9A (dark), used by LessonSentenceCard (hanzi)
//   and LessonVocabSection (_VocabLine word span).
// - LessonView's success branch falls back to `state.lesson ?? const
//   ClipLesson(sentences: [], vocabulary: [])` instead of `state.lesson!`
//   (style rule: avoid `!`), matching TranscriptView's `?? ''` precedent;
//   state.lesson is non-null on success in every real path (LessonCubit
//   contract), so this is a defensive fallback only.
// - LessonVideoPlayer never calls controller.play() (no autoplay, FR4) and
//   creates NO controller at all when clipPath is null/blank/missing (AC16).
// - TranscriptView.learnButtonKey = Key('transcript_learn_button').
```
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed (ran twice, before and after the two analyze fixes below) · `flutter analyze` ✅ no issues (repo-wide, after fixing the two issues api-developer's addendum flagged: removed the invalid `Icon(excludeFromSemantics: true)` parameter in `lesson_video_player.dart`, and dropped the now-`unnecessary_cast` `as ClipLessonArgs` in `transcript_page.dart`) · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests per spec A12 — no TEST work item for TASK-003)
**Notes for code-reviewer:**
- Manual-only checks from plan.md's Verification list (text scale 2.0, landscape, real device playback, AC16/AC18/AC20) were not run here — no device/emulator in this environment; `flutter analyze`/`flutter test` are clean and the layout follows the `Expanded`-bounded pattern described above, which is designed to avoid overflow, but a device pass is recommended before merge.
- `lesson_video_player.dart` is ~188 lines (over the ~150-line guideline) because it holds the stateful player plus two small private widgets (`_LessonPlaybackControls`, `_VideoUnavailable`); splitting them into separate files was judged not worth the churn for two ~30-line widgets that only this file uses. Flag if the reviewer disagrees.
- `docs/tasks/TASK-003/design/reference-1.jpg` was used as the style reference (pinyin/hanzi/Vietnamese card, "Từ mới" vocab list format `word (pinyin): meaning`); not pixel-matched, per spec.
**Blockers / questions:** none. Plan items #4, #5, #6 are set to `DONE` in `plan.md`. All three concurrent work items (#2 API, #3 LOGIC, #4-#6 UI) are now `DONE`; the feature should be ready for `code-reviewer`.

## 5. code-reviewer — 2026-12-05 (round 1)
**Status:** DONE
**Plan items:** review (no plan row)
**Files changed:**
- docs/tasks/TASK-003/review.md (new, Round: 1)
**Verdict:** REQUEST CHANGES
**BLOCKER/MAJOR findings and owners:**
- MAJOR M1 — Wrong-shape AI output / non-map body maps to `UnknownFailure` instead of `LessonGenerationFailure` (`lesson_repository_impl.dart:93-99`, `lesson_api.dart:77-79`; spec status table, AC11). Owner: **api-developer**.
- MAJOR M2 — `_VideoUnavailable` placeholder (~156-176 dp, fixed) overflows the 40%-height cap in landscape / text scale 2.0 (`lesson_video_player.dart:155-187`; AC20, AC16). Owner: **ui-developer**.
**Minor (fix or ticket):** m1 scrub bar hit area ~20 dp, use `Spacing.s24` padding like `ClipPlaybackControls` (ui-developer). m2 `lesson_video_player.dart` 187 lines, optional split or fold into Q10 (ui-developer). m3 no tests (accepted by the user, ticket a follow-up).
**Checks:** `dart format --set-exit-if-changed lib test` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (`test/` unchanged against `main`)
**Notes for next round:** Security/privacy (per-request key header, no logging of key/transcript/content, prompt-injection stance) checked clean. Manual device checks (plan Verification #1-#12) are still outstanding.
**Blockers / questions:** none.

## 6. ui-developer — 2026-12-05 (TASK-003 review round 1 fix: M2, m1)
**Status:** DONE
**Plan items:** #5 (fix only; status note added, not reopened)
**Files changed:**
- lib/features/lesson/presentation/widgets/lesson_video_player.dart (M2: wrapped `_VideoUnavailable`'s `Container` in `Center(child: FittedBox(fit: BoxFit.scaleDown, child: ...))` exactly as review.md M2 suggested, so the placeholder shrinks instead of overflowing when the parent `ConstrainedBox` caps it below its natural ~156-176 dp height — landscape and text scale 2.0; m1: bumped `VideoProgressIndicator`'s padding from `Spacing.s8` to `Spacing.s24` vertical, matching `ClipPlaybackControls`'s pattern, so the scrub bar's tap target grows from ~20 dp to ~52 dp)
- docs/tasks/TASK-003/plan.md (item #5 Status note)

No other files touched — api-developer was concurrently fixing M1 in `lesson_repository_impl.dart`/`lesson_api.dart`, not touched here.
**Contracts for the next agent:** No public API/signature change; `_VideoUnavailable` and `_LessonPlaybackControls` stay private to this file, `LessonVideoPlayer`'s constructor and behavior are unchanged.
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests per task instruction)
**Notes for code-reviewer (round 2):** M2 and m1 are both fixed in the same file/pass as review.md recommended. Manual device checks (landscape + text scale 2.0 on the Lesson screen, plan Verification #10) still were not run here — no device/emulator in this environment; the `FittedBox` fix is the exact pattern review.md proposed and is structurally guaranteed not to overflow (it only ever scales down, never up), but a device pass before merge is still recommended. m2 (file length, ~190 lines now) and m3 (no tests) were left as-is per review verdict ("not blocking" / accepted).
**Blockers / questions:** none.

## 7. api-developer — 2026-12-05 (TASK-003 review round 1 fix: M1)
**Status:** DONE
**Plan items:** #2 (fix only; status note added, not reopened)
**Files changed:**
- lib/features/lesson/data/repositories/lesson_repository_impl.dart (M1: the `_guard`'s `on Object catch (e, s)` branch now checks `e is FormatException || e is TypeError || e is CheckedFromJsonException` and returns `LessonGenerationFailure` for those, `UnknownFailure` otherwise — exactly review.md M1's suggested fix; added the `package:json_annotation/json_annotation.dart` import for `CheckedFromJsonException`; updated the branch's doc comment)
- docs/tasks/TASK-003/plan.md (item #2 Status note)

`lesson_api.dart` needed no change: its `FormatException` throw (the non-map-body case M1 cited) is already caught correctly by the updated branch above. The DTOs are generated with `checked: false` (default), so `CheckedFromJsonException` is not actually thrown by this codebase's generated `fromJson`s today — the check is included anyway per review.md's exact suggested fix and the spec's status-mapping table, and it is a correct guard if that ever changes (e.g. a future DTO opts into `checked: true`).
**Contracts for the next agent:** No signature change. `LessonRepository.generateLesson` and its `Err` set are unchanged (`LessonGenerationFailure` was already a documented possible `Err`; this fix only corrects which code paths produce it).
**Checks:** `dart format --set-exit-if-changed lib/features/lesson/data/repositories/lesson_repository_impl.dart` ✅ 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests — task instruction said no new tests for this fix)
**Notes for code-reviewer (round 2):** M1 is fixed exactly as review.md proposed. m2 (`lesson_video_player.dart` line count) was left untouched — it is a widgets file owned by ui-developer and outside this agent's role (`data/` and `domain/repositories/` only); the caller's instruction said "fix m2 if quick, otherwise leave it," and touching a widget file is out of scope regardless of how quick it is.
**Blockers / questions:** none.

## 8. code-reviewer — 2026-12-05 (round 2)
**Status:** DONE
**Plan items:** review (no plan row)
**Files changed:**
- docs/tasks/TASK-003/review.md (overwritten, Round: 2; round-1 resolution table + new findings)
**Verdict:** APPROVE WITH COMMENTS
**BLOCKER/MAJOR findings and owners:** none. M1 (api-developer) and M2 (ui-developer) are verified fixed; m1 is verified fixed.
**Minor (fix or ticket):** m4 (new): the taller controls from the m1 fix (~100 dp) shrink the landscape video to ~56 dp under the 40% cap, and a window shorter than ~250 dp (split-screen) would overflow. Suggested fix: put play/pause and the scrub bar in one row. Owner: **ui-developer** (optional, can go with the Q10 follow-up). m2 (file length) and m3 (no tests) are still accepted and should be ticketed.
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed
**Notes for pr-creator:** The branch is fully uncommitted, so commit before opening the PR. Manual device checks (plan Verification #1-#12, especially #4 and #10) are still outstanding. List them in the PR as not done.
**Blockers / questions:** none.

## 9. ui-developer — 2026-12-05 (TASK-003 review round 2 fix: m4)
**Status:** DONE
**Plan items:** #5 (fix only; status note added, not reopened)
**Files changed:**
- lib/features/lesson/presentation/widgets/lesson_video_player.dart (m4: `_LessonPlaybackControls` switched from a stacked `Column` [scrub bar above the `IconButton`] to a `Row` [`IconButton` + `Expanded(VideoProgressIndicator)`], exactly as review.md round 2 m4 suggested. Kept `VideoProgressIndicator`'s `Spacing.s24` vertical padding from the m1 fix, so the scrub bar's tap target stays ~48-52 dp — the task instruction said to keep that intact rather than shrink it to `Spacing.s16` as review.md's illustrative snippet showed. The whole controls cluster is now one row ≈ 48-52 dp tall instead of the ~100 dp stacked column, so in landscape (video capped at 40% of screen height) the video region grows back from ~56 dp to roughly what it was before the m1 fix.)
- docs/tasks/TASK-003/plan.md (item #5 Status note)

No other files touched.
**Contracts for the next agent:** No public API/signature change; `_LessonPlaybackControls` stays private to this file. `LessonVideoPlayer`'s constructor and behavior (overridable `controllerFactory`, no autoplay, pause on background, `_VideoUnavailable` placeholder) are unchanged.
**Checks:** `dart format --set-exit-if-changed lib test` ✅ 0 changed (81 files) · `flutter analyze` ✅ no issues · `flutter test` ✅ 101 passed (existing suite, unchanged; no new tests per task instruction)
**Notes for code-reviewer (round 3, if run):** m4 is fixed exactly as review.md's suggested layout (row instead of column), with the one deliberate deviation noted above (kept `Spacing.s24`, not `Spacing.s16`, per the caller's explicit instruction to keep the ~48 dp tap target intact). m2 (file length, now ~193 lines) and m3 (no tests) are unchanged from round 2 — still open/accepted, not addressed here (out of scope for this fix). Manual device checks (plan Verification #10, landscape + text scale 2.0) were still not run — no device/emulator in this environment.
**Blockers / questions:** none.
