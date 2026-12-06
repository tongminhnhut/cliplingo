# Review — feature/TASK-006-transcribe-perf-persistence

Round: 2

**Scope:** 59 files changed, +9577/−346 lines. Base: `feature/TASK-005-ui-redesign`
**Checks:** format ✅ (111 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (102 passed, 0 failed)
**No automated tests were added** by explicit product decision (Q11); not flagged as BLOCKER/MAJOR per instructions. Worth repeating only once: the `createTemp` bug that silently defeated audio-only upload (fixed by api-developer, see handoff #2) survived the full 102-test suite because it mocks `AudioExtractor` — concrete evidence that this feature's correctness currently rests on manual verification, which was only partially done (simulator only, no Android, per handoff #3).

**Acceptance criteria:** reviewed against `spec.md`'s FR1–FR21/AC1–AC25. All items the architect's audit marked DONE were spot-checked by re-reading the actual code (not trusted blindly) and matched the claims. Item #2's baseline table is informational, not a code-correctness item. Item #17 manual verification is partial but disclosed and out of scope for this static review per the task instructions.

## Findings

### [MAJOR] Silent, unlogged exception swallowing around audio extraction — the exact pattern that already hid a critical bug once
**Where:**
- `lib/features/lesson/data/repositories/transcription_repository_impl.dart:80-99` (the `try { ... } on Object { // comment, no log }` around temp-dir creation + `_extractor.extract(...)`)
- `lib/features/lesson/data/datasources/audio_extractor.dart:42-106` (the outer `on Object { return const ExtractionFailed(); }` wrapping the whole probe/encode flow)

**Problem:** Both catch blocks catch `Object` (i.e. everything, including non-`Exception` errors) and return/fall through with zero logging — not even a `kDebugMode`-gated line. The only trace is a source comment ("A temporary directory or the native plugin can be unavailable."). This is structurally identical to the bug the api-developer found and fixed earlier in this same task (handoff #2): `Directory(...).createTemp()` always threw `PathNotFoundException`, was swallowed by this very `on Object {}`, and every call silently fell back to uploading the full original video — the one thing this task exists to avoid (FR1–FR5). The fix removed that one specific throw site, but the catch itself, which is what actually hid the bug, is unchanged.

**Why it matters:** If any future exception occurs here — a platform-channel hiccup, a permissions error, an FFmpeg plugin regression, a future refactor that reintroduces a path bug — audio-only upload will again silently degrade to full-video upload (defeating NFR1/FR1), with no debug log, no crash report, nothing to catch it except another manual benchmarking session like the one that found the last occurrence. The existing 102-test suite cannot catch this either, since it mocks `AudioExtractor`.

**Fix:** Log the caught error (type only, matching the file's existing `kDebugMode`/privacy conventions, e.g. `_logger.w('Audio extraction unavailable: ${error.runtimeType}')` in `transcription_repository_impl.dart`, and similarly in `audio_extractor.dart`'s outer catch) so a fallback-to-full-video event is at minimum visible in debug logs and ideally counted/flagged for future telemetry. Consider also narrowing `on Object` to the specific exception types actually expected (`FileSystemException`, `PlatformException`) so a genuinely unexpected error doesn't get silently absorbed either.

### [MINOR] Deferred cleanup items left exactly as flagged by the architect, not actioned
**Where:** `lib/core/theme/glass_tokens.dart:19,50,70,93,111,123,141-143`, `lib/core/theme/app_palette.dart:15,18`
**Problem:** `GlassTokens.videoBackdrop` / `AppPalette.videoBackdropLight`/`videoBackdropDark` are now unused by any widget (confirmed via `grep`) since `FixedAspectVideoFrame`'s backdrop went fully transparent, but the fields are still defined, threaded through `copyWith`/`lerp`, and ADR-0006 was not updated to drop the mention.
**Why it matters:** Dead theme tokens that still participate in `copyWith`/`lerp` are a small maintenance trap for the next person extending `GlassTokens` (e.g. in a tween) and a doc/code mismatch.
**Fix:** Either remove the three members now (per the plan's own stated default), or keep them but add a one-line `// unused since TASK-006, kept for a possible future opaque-backdrop mode` note and update ADR-0006. This was already flagged by the architect's handoff as "left for the reviewer" — recording the decision here: no functional risk, low priority, author's call.

### [MINOR] `home_lesson_entry.dart` not split out as the plan specified
**Where:** `lib/features/home/presentation/widgets/home_day_section.dart:59-75`
**Problem:** The plan's file list called for a separate `home_lesson_entry.dart` widget for the tappable lesson row; it was inlined into `home_day_section.dart` instead (disclosed in handoff #1, item #12).
**Why it matters:** Purely structural; the file is still under the ~150-line convention (87 lines) and the behavior (Semantics, 48dp target via `ListTile`, chevron) is correct. No functional issue, just a documented deviation worth a maintainer's nod.
**Fix:** Optional — split out if `HomeDaySection` grows further; not required now.

### [NIT] `_LessonVideo`'s `unavailable` detection re-checks `File(path).existsSync()` synchronously on the UI thread
**Where:** `lib/features/lesson/presentation/pages/lesson_page.dart:197-203`
**Problem:** `_initController` calls `File(path).existsSync()` synchronously in `initState`/`didUpdateWidget`-adjacent code before creating the controller.
**Why it matters:** For a local file this is normally sub-millisecond, but it is still a sync disk stat on the UI thread; on a slow/throttled device or a path on removable storage it could cause a visible frame hitch. Not worth blocking on, just a note for anyone chasing jank later.
**Fix:** Not required; if it ever becomes measurable, move the check off the UI thread (e.g. combine with `VideoPlayerController.initialize()`'s own error path instead of pre-checking).

## Good things
- The fingerprinting/collision tradeoff (hash of size + first/last 1 MiB, not the whole file) is explicitly reasoned about and accepted in ADR-0008 — a deliberate, documented decision rather than an oversight, and consistent with what the code actually does (verified by reading `ClipFingerprinter`).
- `LessonState.copyWith` correctly resets `transcriptionStage`/`uploadPercent` to `null` whenever `status` is not `transcribing`, and the saved-lesson reopen path (`LessonCubit.load()` → `SavedLessonSource` branch) genuinely never touches the network — confirmed by reading the code path, not just trusting the claim in handoff.md.
- `LessonPage`'s `BlocSelector` keyed on `(videoPath, unavailable)` combined with the phase-area `BlocBuilder`'s explicit `buildWhen` (excluding `videoPath`) correctly isolates upload-progress rebuilds from the video widget subtree — verified directly, not assumed.

## Verdict (Round 1): APPROVE WITH COMMENTS

No blockers found. One MAJOR (unlogged silent exception swallowing around audio extraction, in two spots) should be fixed before merge given this exact pattern already hid a real bug once in this task; the MINOR/NIT items are optional cleanup, already disclosed by prior agents, and can ship as-is or be picked up in a fast follow-up at the author's discretion.

---

## Round 2 — verification of the MAJOR fix (handoff #5)

**Scope of this round:** verify the logging fix for the Round 1 MAJOR finding only
(`lib/features/lesson/data/datasources/audio_extractor.dart`,
`lib/features/lesson/data/repositories/transcription_repository_impl.dart`), confirm no
regression, and give a final verdict. Diff base for this round: `acbec22..HEAD`
(commit `7c2b29d`, "fix(lesson): log swallowed exceptions in audio extraction fallback").

**Checks:** format ✅ (111 files, 0 changed) · analyze ✅ (no issues) · tests ✅ (102 passed, 0 failed)

**Diff reviewed (full, both files):**
```diff
 class AudioExtractor {
-  const AudioExtractor();
+  AudioExtractor({Logger? logger}) : _logger = logger ?? Logger();
+  final Logger _logger;
   ...
-    } on Object {
+    } on Object catch (error, stackTrace) {
+      _logger.w('Audio extraction unavailable: ${error.runtimeType}', stackTrace: stackTrace);
       return const ExtractionFailed();
     }

   TranscriptionRepositoryImpl(
     this._api, {
-    AudioExtractor extractor = const AudioExtractor(),
+    AudioExtractor? extractor,
     ...
-  }) : _extractor = extractor,
+  }) : _extractor = extractor ?? AudioExtractor(),
   ...
-      } on Object {
+      } on Object catch (error, stackTrace) {
         // A temporary directory or the native plugin can be unavailable.
+        _logger.w('Audio extraction unavailable: ${error.runtimeType}', stackTrace: stackTrace);
       }
```

### Verification against the Round 1 finding
- **Logging added at both sites named in Round 1.** `audio_extractor.dart:107-116` (outer
  `on Object` wrapping the whole probe/encode flow) and
  `transcription_repository_impl.dart:97-107` (the `on Object` around temp-dir creation +
  `_extractor.extract(...)`) both now log via `_logger.w(...)`.
- **No paths, filenames, clip content or exception messages are logged.** Both call sites
  log only the string literal `'Audio extraction unavailable: ${error.runtimeType}'` plus the
  `stackTrace` object passed to the `Logger` (which the project's existing `logger` package
  renders as frame locations, not arbitrary data) — consistent with the file's pre-existing
  logging style (`_logger.e('Transcription failed: ${error.runtimeType}')`,
  `_logger.w('Temporary audio cleanup failed')`) and with NFR6.
- **Fallback behaviour is unchanged.** In `audio_extractor.dart` the catch still returns
  `const ExtractionFailed()`, exactly as before. In `transcription_repository_impl.dart` the
  catch block still falls through with `extraction` left at its pre-declared
  `ExtractionFailed()` value (line 79), hitting the same FR4 fallback path as before the fix.
  No new exception types are caught, no control flow branches changed, no return value
  changed — this is a pure logging addition, confirmed by reading the full diff above (not
  just the summary in handoff.md).
- **Constructor change is safe.** `AudioExtractor` is no longer `const`-constructible (it now
  holds a `Logger` field), and `TranscriptionRepositoryImpl`'s `extractor` default moved from
  a static `const AudioExtractor()` to `extractor ?? AudioExtractor()` evaluated in the
  initializer list. Checked `lib/app/di.dart`: it never passes `extractor` explicitly, so the
  DI call site is unaffected. No other call site in `lib/` or `test/` constructs
  `AudioExtractor()` directly (grep confirmed) or relies on `const`, so this is not a breaking
  change.
- **No regression.** `git diff acbec22..HEAD --stat` touches exactly these two source files
  (plus docs); `flutter analyze`, `dart format --set-exit-if-changed`, and the full
  `flutter test` suite (102/102) all pass, matching the pre-fix baseline exactly.

**Finding closed:** the Round 1 MAJOR (silent, unlogged exception swallowing around audio
extraction) is resolved. No new issues found in this round.

## Verdict (Round 2): APPROVE

No blockers, no majors outstanding. The only open items are the two Round 1 MINORs (dead
`GlassTokens.videoBackdrop`/`AppPalette.videoBackdrop*` tokens, and `home_lesson_entry.dart`
not split out as planned) — both author's-discretion, non-blocking, already disclosed — and
the pre-existing, explicitly out-of-scope note that plan item #17's manual device matrix is
partial (iOS simulator only, no Android), which the task's own instructions (NFR10/Q11) treat
as a disclosed limitation, not a merge blocker. This branch is ready for `pr-creator`.
