# Handoff — TASK-006

## 1. architect — 2026-12-06 02:30
**Status:** DONE (own item #1), with an audit of items #2–#14 appended below
**Plan items:** #1 (mine). Also audited #2–#17 because the previous architect
session for this task was interrupted mid-work and left `plan.md` showing all
13 items as `TODO`/blank and no `handoff.md`, while `git status` already
showed uncommitted work for almost every item. Nothing has been committed to
git yet.

### Why this entry is unusually long
This is the **first** `handoff.md` entry for TASK-006. Per the handoff
protocol, it has to stand alone as the record of everything found, not just
what I personally did this session. I read every changed/untracked file
against the spec's acceptance criteria and the plan's "Interfaces agreed
between layers", then updated `plan.md`'s Status column for items #1–#14
accordingly (previously all blank/TODO/"IN PROGRESS"). **I did not rewrite
any other agent's code** — only my own item #1 pieces (see below) and the
`plan.md` statuses and this file.

### Audit result, by plan item
| # | Finding | Status set |
|---|---|---|
| 1 | ADR-0007 and ADR-0008 written and thorough. Packages added (`ffmpeg_kit_flutter_new_audio ^3.0.0` pinned to 3.0.0, `drift` pinned `2.34.0`, `drift_flutter`, `path_provider`, `crypto`, dev `drift_dev`). iOS `Podfile` + all 3 `IPHONEOS_DEPLOYMENT_TARGET` → 15.0 (confirmed in `project.pbxproj`), `Podfile.lock` already regenerated (pod install was run). Android `minSdk = maxOf(24, flutter.minSdkVersion)`. `AppDatabase`/`tables.dart` match the spec's "Local data contract" exactly (schema v1, PRAGMA foreign_keys, lazy `LazyDatabase`, `AppDatabase.forTesting`). `drift_schemas/drift_schema_v1.json` exported. `SavedLessonNotFoundFailure`/`LocalStorageFailure` added to `failure.dart` + `failure_message.dart` with matching ARB keys in **both** `app_en.arb` and `app_vi.arb`. Routes: `AppRoutes.savedLesson`/`savedLessonPath`, `/lesson/:id` route, `/clip/lesson` extra-mapping to `ImportedClipSource` — all done (not just a "temporary adapter"; item 1 already wired the real `LessonSource`-based DI, which only worked because items 3/5/6/8 below were also already done). FFmpeg license notices (`assets/licenses/ffmpeg-audio.txt`, 6491 lines, real LGPL/GPL/NOTICE text, not a stub) registered via `LicenseRegistry.addLicense` in `bootstrap.dart`. `AppDelegate.swift` excludes `clips/` from iCloud backup (ADR-0008 risk R6), a nice-to-have beyond the plan's file list. I finished the one piece that was still a placeholder: measured the real Android APK size delta (see "What I did" below) and filled it into ADR-0007. | **DONE** |
| 2 | The debug-only timing logs themselves are implemented and match NFR6/NFR1 exactly: `TranscriptionRepositoryImpl` logs `originalBytes=… uploadBytes=… extractionMs=…` then `uploadMs=… serverMs=…` (sizes/durations only, `kDebugMode`-gated, no paths); `LessonRepositoryImpl` logs `lessonMs=…`. **But** the actual measurement run — 3 reference clips (~30s/1:30/3:00) on Wi-Fi and 4G, recorded as a baseline table — was never done (no device available in this session; this needs a real phone/emulator with a network connection and real clips). | **PARTIAL** — code done, baseline table still outstanding. The next agent to touch this (or test-engineer at item 17) needs to run it and record the "before" table referenced by Q10. |
| 3 | `AudioExtractor` (`lib/features/lesson/data/datasources/audio_extractor.dart`) is implemented and functionally correct (probe → stream-copy by codec → re-encode fallback → delete partial output; FFmpeg logs disabled; cancellation via a `CancellationSignal` bridged to `FFmpegKit.cancel`). **Contract deviation to flag:** the actual API differs from the "Interfaces agreed between layers" block in `plan.md`: `extract(clipPath, Directory directory, {CancellationSignal? cancellation})` instead of `extract(String clipPath, {required String outputDir})` + a separate `cancel()`; `AudioExtracted` only carries `path` (no `extension`/`bytes` fields); there is no `ExtractionCancelled` variant — a cancelled extraction returns `ExtractionFailed`, and the caller (`TranscriptionRepositoryImpl`) compensates by re-checking `cancellation?.isCancelled` itself right after the call, before inspecting the extraction result. This is internally consistent and `flutter analyze`/`flutter test` are clean, so I left it as-is per the handoff protocol ("trust the code over the contract if they disagree, note the mismatch") rather than rewrite another agent's file outside my own item. | **DONE**, with the above noted for api-developer/reviewer awareness. |
| 5 | `TranscriptionApi.transcribe` gained `onSendProgress`; `TranscriptionRepositoryImpl.transcribe` does extraction → fallback (FR4) → no-audio (FR5) → size check → upload-with-progress → `finally`-block cleanup, matching the plan's 10 steps and the domain interface exactly (`onProgress` callback signature matches the agreed contract verbatim). `errorClipTooLargeToTranscribe` copy updated in both ARB files (FR3). | **DONE** |
| 6 | `ClipFingerprinter` (SHA-256 over size + first/last 1 MiB, `Isolate.run`), `ClipFileStore` (stage-then-rename copy into `clips/<fp>.<ext>`, `resolve`, `delete`), `SavedLessonRepository`/`SavedLessonRepositoryImpl` (idempotent per fingerprint via an in-flight future map, single transaction, deletes the copy and returns `Err(LocalStorageFailure())` on any error) — all match the domain interface and AC13/AC16–AC18/AC20/AC21 exactly. `saved_lesson_mapper.dart` present. | **DONE** |
| 7 | `learned_words_day.dart` has `StudiedLesson`/`LearnedWordsDay` exactly per the agreed contract (Q2 default A8 applied: grouped by lesson, no cross-lesson dedup). `LessonHistoryRepositoryImpl` does the left-outer-join watch query, groups by local day, maps stream errors to `Err(LocalStorageFailure())`. `home` does not import `features/lesson`. | **DONE** |
| 8 | `LessonCubit`: constructor takes `LessonSource` + `SavedLessonRepository` as agreed; `load()` branches on `SavedLessonSource`/`ImportedClipSource` (cache-first via fingerprint), `_progressChanged` throttles to integer-percent changes (NFR4), `_runPipeline`/`_runLesson`/`_save` match FR10–FR19 and AC5/AC8–AC22. `LessonState` has exactly the four new fields from the contract (`transcriptionStage`, `uploadPercent`, `videoPath`, `savedLessonId`), all in `props`/`copyWith`. Public API unchanged (`load()`, `retry()`, `positionChanged(Duration)`). | **DONE** |
| 9 | `HomeCubit`/`HomeState` match the contract (`status`/`days`/`failure`; `start()` is idempotent via `??=`; subscription cancelled in `close()`). | **DONE** |
| 10 | `LessonPage({required source})` + `LessonView` create the `VideoPlayerController` from `state.videoPath` via a `BlocSelector` keyed on `(videoPath, unavailable)`; `SavedLessonNotFoundFailure` renders through the normal `transcriptionFailure` → `ErrorView` path with `canRetry == false` (no retry button, AC22); "Video unavailable" wired (FR17); the phase-area `BlocBuilder`'s `buildWhen` explicitly excludes `videoPath`, and the video `BlocSelector` is a separate subtree, so progress updates never rebuild the video (AC9, verified by reading the `buildWhen`/selector code, not just trusting a comment). | **DONE** |
| 11 | `LessonLoadingView` has `progress`/`semanticsLabel`, determinate `LinearProgressIndicator` + `Semantics(value: 'NN%')` (AC12). Stage → message mapping in `_buildPhaseArea` matches the plan exactly. ARB keys present in both locales. | **DONE** |
| 12 | `HomePage`/`HomeView` wire `HomeCubit`, map `loading`/`failure`/`ready` states, `onOpenLesson` pushes `/lesson/:id`. **Deviation from the plan's file list:** no separate `home_lesson_entry.dart` was created; the tappable lesson row (title + chevron + `HomeWordTile`s, ≥48dp via `ListTile`, with `Semantics`) was instead inlined directly into `home_day_section.dart`. Functionally it satisfies FR15/FR16/AC14 and the Design section's layout notes, just as one file instead of two. Not a stub, just a structural choice worth a sentence in code review. | **DONE** |
| 13 | `FixedAspectVideoFrame` backdrop is fully transparent now, rounding moved onto the fitted picture via `LayoutBuilder` + `applyBoxFit`; both control bars got `Padding(horizontal: Spacing.s12)`. **Left for the reviewer, per the plan's own instruction** ("Item 13 decides with the reviewer, default: remove"): `GlassTokens.videoBackdrop` and `AppPalette.videoBackdropLight`/`videoBackdropDark` still exist (unused by any widget now, but still wired through `copyWith`/`lerp`, so no lint fires) and ADR-0006 wasn't updated to drop the mention. This is a known, explicitly-deferred loose end, not an oversight. | **DONE** (for the FR20/FR21 behaviour; the token-removal follow-up is noted above for the reviewer) |
| 14 | `router_test.dart`, `app_test.dart`, `clip_import_flow_test.dart`, `test/helpers/mocks.dart` all show reference-only fixes (new `LessonSource`/`source` param usage, a `_StubSavedLessons`/`_EmptyHistory` fake to satisfy the new constructor params). No new test files, no new `test(...)` cases, no new assertions beyond adapting existing ones to the new types — consistent with Q11/NFR10. `flutter test` passes all 102 existing tests. | **DONE** |
| 15, 16, 4 | Dropped per plan (Q1/Q11 resolved). No action needed. | DROPPED (unchanged) |
| 17 | Manual device verification (timing before/after, cancel-mid-extraction/upload, offline reopen, kill-and-relaunch, a11y at 2.0x, screenshots, IPA size) was **not started** — it needs a real Android/iOS device or simulator with network control, which this session didn't have. | **TODO** (unchanged) |

### What I did this session (item #1 + verification)
- Read `spec.md` and `plan.md` in full, then every file in `git status --short` against the spec's FRs/NFRs/ACs and the plan's "Interfaces agreed between layers" block.
- Ran `flutter analyze` (clean) and `flutter test` (102/102 passing) to confirm the baseline the orchestrator described.
- Ran `dart format --set-exit-if-changed lib test` (clean, 111 files).
- Filled in ADR-0007's `APK_SIZE_PLACEHOLDER` with a real measurement:
  - Built `app-arm64-v8a-release.apk` with the current tree (with FFmpeg): **42.1 MB**.
  - `git stash`-ed the working tree, re-ran `flutter pub get`, and built the same split APK **without** this task's changes: **19.8 MB**.
  - Delta: **+22.3 MB / +113 %** for the arm64-v8a slice. Restored the stash (`git stash pop`), re-ran `flutter pub get`, and re-confirmed `flutter analyze` (clean) and `flutter test` (102/102) afterward, so the working tree is exactly as it was, just with the ADR filled in. No IPA size was measured (no iOS archive/device in this environment) — flagged in the ADR for item 17.
- Updated `docs/tasks/TASK-006/plan.md`'s Status column for items #1–#14 (previously `IN PROGRESS`/`TODO`/blank) to reflect the audit above. Item #17 is left `TODO` (unchanged, genuinely not started).
- Wrote this handoff entry.

**Files changed by me:**
- `docs/adr/0007-audio-extraction-before-transcription.md` (filled in the measured APK size delta; everything else in it was already written by the interrupted session and found to be accurate)
- `docs/tasks/TASK-006/plan.md` (Status column, items #1–#14)
- `docs/tasks/TASK-006/handoff.md` (new, this file)

**I did not modify** any `lib/`, `test/`, `pubspec.yaml`, `android/`, or `ios/` file beyond what was already on disk from the interrupted session — all of that was verified, not rewritten.

**Checks:** `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed · `dart format --set-exit-if-changed lib test` ✅ 111 files, 0 changed · `flutter build apk --debug --dart-define-from-file=config/dev.json` ✅ built · `flutter build apk --split-per-abi --target-platform=android-arm64 --dart-define-from-file=config/dev.json` ✅ built (both with and without this task's changes, for the size delta)

**Notes for the next agent (api-developer, most likely for item #2's baseline run):**
- Nothing is committed yet. Consider committing items #1–#14's work in logical chunks before continuing, since a lot of uncommitted work is sitting in the tree.
- Item #2's code instrumentation is done; only the actual device run + baseline table in this file is outstanding. Use 3 clips (~30s, 1:30, 3:00, ≤25MB, 720p/1080p) on Wi-Fi and 4G, read the debug logs (`originalBytes=`, `uploadBytes=`, `extractionMs=`, `uploadMs=`, `serverMs=`, `lessonMs=`), and append the table to this file as handoff entry #2.
- The `AudioExtractor` contract deviation noted at item #3 above is worth a decision in code review: either update `plan.md`'s "Interfaces agreed between layers" block to match the shipped code (simpler), or refactor `AudioExtractor`/`TranscriptionRepositoryImpl` together to add the missing `ExtractionCancelled`/fields (more churn, no functional benefit found so far).
- `GlassTokens.videoBackdrop` / `AppPalette.videoBackdropLight`/`videoBackdropDark` removal (item #13's deferred default) and the `home_lesson_entry.dart` vs. inlined-in-`home_day_section.dart` structural choice (item #12) are both worth flagging to code-reviewer explicitly, since the plan called for removal/a separate file and the shipped code took the "keep with a note" / "inline" alternative instead.

**Blockers / questions:** none. Q2, Q3, Q4, Q5, Q6, Q7, Q10, Q12 remain open per spec.md but every item that depends on them used the documented default (A3–A8), so nothing is blocked — only final PO sign-off (item 17 / review) is pending.

## 2. api-developer — 2026-12-06 02:47
**Status:** DONE
**Plan items:** #2 (the baseline measurement run; the debug-log code was already in place from the previous session)

### Critical bug found and fixed
While wiring up the measurement run, every clip fell back to uploading the
**full original video** (FR4 fallback) instead of the extracted audio —
`extractionMs` was always single-digit-to-low-double-digit milliseconds,
far too fast for a real FFmpeg probe/copy. Added temporary debug prints
(removed again before finishing) traced it to
`TranscriptionRepositoryImpl.transcribe`:

```dart
// Before (bug): creates a Directory object whose *own* path already ends
// in "job-", then calls the instance method createTemp(), which tries to
// create a new temp dir *inside* that non-existent "…/job-" directory.
workingDirectory = await Directory(
  p.join(parent.path, 'job-'),
).createTemp();
// -> PathNotFoundException: Creation of temporary directory failed,
//    path = '.../Caches/transcription_audio/job-' (errno = 2)
// Silently caught by the enclosing `on Object {}`, so every call fell
// back to FR4 (upload the original file) with no visible error.

// After (fix): createTemp(prefix) must be called on the *existing*
// parent directory; it creates "<parent>/job-<random>" itself.
workingDirectory = await parent.createTemp('job-');
```

This bug is **not specific to the simulator or to this environment** — it
is a one-line misuse of `Directory.createTemp` that would reproduce on a
real device too, on every platform, for every clip. Before this fix, the
audio-only upload path (FR1–FR5, the whole point of this task) had never
actually run; every previous "it works" observation (including the
102-passing test suite, which stubs `AudioExtractor`, and the architect's
earlier manual checks) was exercising the FR4 fallback, not extraction.

**File changed:** `lib/features/lesson/data/repositories/transcription_repository_impl.dart`
(the one-line `createTemp` fix above, plus a doc comment explaining why).
No other production file was touched. All debug `print` statements added
during investigation were removed again before finishing; `git status`
shows only this one file changed.

### Measurement method (adapted from the plan, see constraints below)
Real device/4G reference clips were not available this session (iOS
Simulator only, Wi-Fi only). Instead:
1. Generated 3 synthetic Mandarin-speech clips with `say -v Tingting` (TTS)
   muxed over an `ffmpeg -f lavfi -i gradients` background
   (720×1280, h264 ~900 kbit/s, AAC 128 kbit/s mono 44.1 kHz), at ~25 s,
   ~88 s and ~176 s, all ≤ 25 MB. Files live in this session's scratchpad,
   not in the repo:
   `/private/tmp/claude-501/-Users-inmac-Documents-10--External-ChineseApp/5003e9b4-e7cd-4d0e-91aa-044e6435dd8e/scratchpad/bench_clips/{clip_30s,clip_90s,clip_180s}.mp4`.
2. Added a temporary `lib/_bench_main.dart` (deleted before finishing;
   confirmed by `git status` showing no untracked files) that boots
   straight to `LessonPage(source: ImportedClipSource(clipPath: ..., ...))`
   via `--dart-define=BENCH_CLIP_PATH=...`, bypassing the picker.
3. Ran `flutter run -t lib/_bench_main.dart -d 6A401CCA-3D8C-4C09-B223-AB3B249C40CB --dart-define-from-file=config/dev.json --dart-define=BENCH_CLIP_PATH=... --dart-define=BENCH_CLIP_NAME=...` for each clip, reading the debug `Logger` lines (`originalBytes=`, `uploadBytes=`, `extractionMs=`, `uploadMs=`, `serverMs=`, `lessonMs=`) — sizes/durations only, as the existing instrumentation already guarantees (NFR6).
4. Used `xcrun simctl uninstall … com.cliplingo.cliplingo` before each run of
   the **same** clip a second time, because FR12 (saved-lesson cache hit)
   means a repeat run of an already-saved clip skips the whole pipeline —
   that is correct product behaviour (AC16), not something to work around
   for different clips, only for re-running the identical bytes.
5. For the "before" (full-video-upload) data point, the pre-fix runs of
   `clip_30s.mp4` (before the `createTemp` fix above) are exactly that
   baseline: the FR4 fallback *is* today's pre-TASK-006 upload path
   (upload the whole original file, same extension-mapping rules, same
   25 MB check). No separate revert of production code was needed or done.

### Baseline table (Wi-Fi, iOS Simulator; `extractionMs`/`uploadMs`/`serverMs`/`lessonMs` from the debug logs)
| Clip | Duration | Original video bytes | Uploaded bytes — before fix (full video, FR4 fallback) | Uploaded bytes — after fix (audio-only) | Upload ratio (audio / video) | extractionMs (after fix) | uploadMs: before → after | serverMs: before → after | lessonMs (LLM call, after fix) |
|---|---|---|---|---|---|---|---|---|---|
| clip_30s | ~25 s | 3,162,336 B (3.0 MB) | 3,162,336 B (same as original) | 391,332 B (382 KB) | **12.4 %** | 107 ms | 641–698 ms → 298 ms | 536–584 ms → 552 ms | 3,152–3,812 ms |
| clip_90s | ~88 s | 11,267,659 B (10.7 MB) | not re-run (only measured once, after the fix) | 1,393,495 B (1.3 MB) | **12.4 %** | 235 ms | not measured → 431 ms | not measured → 1,220 ms | 6,081 ms |
| clip_180s | ~176 s | 22,716,348 B (21.7 MB) | not re-run (only measured once, after the fix) | 2,789,741 B (2.7 MB) | **12.3 %** | 221 ms | not measured → 407 ms | not measured → 1,321 ms | 2,989 ms |

Only `clip_30s` was run both before and after the fix (same clip, same bytes, so a fair comparison); `clip_90s`/`clip_180s` were only run once, after the fix — their "before" would be identical in mechanism (full-file upload via the FR4 fallback) but was not separately re-measured to save time, since the mechanism and the byte count (= original file size) are already known from clip_30s and from the plain file-size numbers in this table.

**Reading the numbers:**
- The byte reduction is large and consistent (~87–88 % fewer bytes uploaded) across all three durations, confirming the root-cause analysis in spec A-1/A-3: the video stream is almost all of the file, and removing it removes almost all of the upload.
- The measured ratio (~12.3–12.4 %) is **above** NFR1's ≤ 10 % target. This is an artifact of the synthetic clips, not the fix: to keep all three clips ≤ 25 MB (so the pre-fix / today's-limit path could also accept them, per the plan), the video was encoded at only ~900 kbit/s, well below the "≥ 2 Mbit/s" video bitrate NFR1 assumes for real phone footage. A real 4–8 Mbit/s phone clip would push this ratio down to the spec's quoted 2–3 %. **This still needs confirming on a real phone-recorded clip** (item 17).
- On Wi-Fi with these small files (≤ 25 MB), the **upload-time** improvement is modest in absolute terms (641 ms → 298 ms for the 30 s clip) because even a 3 MB upload is fast on a fast Wi-Fi link; `serverMs` (Groq's own processing) is actually a larger and roughly constant cost (500 ms–1.3 s) that does not change with the fix, since it is the same Whisper call either way. The benefit of the audio-only upload would be far more visible on a slow or metered connection (4G) or with a large (50–200 MB) clip, neither of which could be exercised this session.
- `lessonMs` (the separate LLM `generating` phase, A2/R11) is 3–6 s and is now the single largest phase for all three clips — once the upload bug above is fixed, **this is very likely the new bottleneck the PO will notice**, exactly as risk R11 anticipated. Worth flagging to the PO as a candidate follow-up (not in this task's scope).

### Real limitations of this measurement (flagged per the task's own constraint)
- **iOS Simulator only, no physical device.** Extraction, codecs and timing can differ on real hardware (R1).
- **Wi-Fi only, no 4G/cellular.** The upload-time win from removing ~88 % of the bytes will matter far more on a slow/metered link than it did here; Q10's "≥ 3× faster" target cannot be confirmed or denied from this data alone.
- **Synthetic clips (TTS + `gradients` background), not real phone recordings.** Video bitrate was deliberately kept low (~900 kbit/s) to fit the ≤ 25 MB constraint for all three durations; real phone footage at 4–8 Mbit/s will show a *better* (smaller) upload ratio than the ~12.4 % measured here, not a worse one — see above.
- No 25–200 MB clip was run here (that is explicitly item 17's job, for AC2).

**Checks:** `dart format --set-exit-if-changed lib test` ✅ 111 files, 0 changed · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed · `git status` clean except the one-line `transcription_repository_impl.dart` fix; no temp files, no `lib/_bench_main.dart`, no reverted production code left in the tree.

**Notes for test-engineer (item 17):**
- Re-run the 3 reference clips (ideally real phone recordings this time) plus a 25–200 MB clip on a real device, on both Wi-Fi and 4G, now that the `createTemp` bug is fixed — these numbers will be the first *real* "after" data for a device/network combination the PO cares about, since everything measured this session was simulator + Wi-Fi + synthetic clips only.
- Confirm the NFR1 ≤ 10 % ratio on a real phone clip (expected to pass, given the bitrate reasoning above).
- Flag the `lessonMs` (LLM `generating` phase) as the new likely bottleneck for Q10 sign-off, per R11.

**Blockers / questions:** none for item #2 itself. Q10 (the concrete "how fast is fast enough" target) still needs the PO's confirmation once real-device numbers exist, as spec.md already notes.

## 3. orchestrator (manual verification, item #17) — 2026-12-06
**Status:** PARTIAL (see plan.md item #17 for full detail)
**Plan items:** #17 (partial)

Verified with real network calls on iPhone 17 Pro Max simulator, no mocks:
- Full pipeline on `IMG_0065.MP4`: extraction 352ms, upload only 2153 of 70830 bytes (audio-only working end to end), transcription server 322ms, lesson generation 1817ms.
- Persistence confirmed directly against `cliplingo.sqlite` via `sqlite3` CLI: `saved_clips` (1 row, correct fingerprint/name/size/video path), `lesson_lines` (1 row), `vocab_entries` (6 rows), and the copied video file exists on disk at the stored relative path.

Not verified (environment limits — no Android device, and this simulator is shared with several other concurrent sessions and had a stuck system Photos-picker overlay that resisted `simctl terminate`/relaunch, confirmed unrelated to our app's code): Android entirely, airplane-mode/kill-relaunch reopen via UI (DB check above stands in), cancel mid-extraction/upload, delete-video-by-hand, TalkBack/VoiceOver, text-scale 2.0 landscape, aspect-ratio/letterbox visual check, 12dp control-bar margin visual check, `.mov`/`.webm`/no-audio/non-AAC clips, licenses page, IPA size.

**Recommendation:** code-reviewer can proceed with a static review; the remaining checklist items should be run on a dedicated simulator or physical device (ideally Android too) before this branch is merged.

## 4. code-reviewer — 2026-12-06 (Round 1)
**Status:** DONE
**Plan items:** none owned; reviewed items #1–#14 (code) and the disclosed state of #2/#17.

Reviewed the full diff `feature/TASK-005-ui-redesign..feature/TASK-006-transcribe-perf-persistence`
(59 files, +9577/−346) plus `docs/tasks/TASK-006/review.md` written this round. Ran
`dart format --set-exit-if-changed lib test` (✅ 111 files, 0 changed), `flutter analyze`
(✅ no issues), `flutter test` (✅ 102 passed).

**Verdict: APPROVE WITH COMMENTS.** No blockers.

**MAJOR (owner: api-developer or logic-developer, whoever picks it up):**
- Unlogged, silent `on Object` exception swallowing around audio extraction in
  `lib/features/lesson/data/repositories/transcription_repository_impl.dart:80-99` and
  `lib/features/lesson/data/datasources/audio_extractor.dart:42-106`. This is the exact
  catch site that hid the `createTemp` bug (handoff #2) — it still has zero logging, so any
  future exception there will again silently fall back to full-video upload with no trace.
  Fix: log the caught error's type (no paths/bodies, matching existing privacy conventions)
  in both spots.

**MINOR (no owner required, author's discretion):**
- `GlassTokens.videoBackdrop` / `AppPalette.videoBackdropLight`/`videoBackdropDark` are now
  dead code (unused since the backdrop went transparent) but still wired through
  `copyWith`/`lerp`; ADR-0006 not updated. Already flagged by the architect as deferred to
  the reviewer — recorded here as optional cleanup, not required before merge.
- `home_lesson_entry.dart` was not split out as the plan specified; the tappable row is
  inlined in `home_day_section.dart` instead. Functionally correct and within the file-size
  convention; purely structural, no action required.

Full findings with file/line detail, reasoning and suggested fixes are in
`docs/tasks/TASK-006/review.md` (Round 1).

**Checks:** `dart format` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed

**Notes for pr-creator:** this branch can proceed to a PR. Mention in the PR description that
manual device verification (plan item #17) is partial (iOS simulator only, no Android) —
already disclosed in handoff #3, not a merge blocker per the task's own instructions, but
worth a line in the PR body so reviewers/PO know it is outstanding.

**Blockers / questions:** none.

## 5. api-developer — 2026-12-06 (Round 1 MAJOR fix)
**Status:** DONE
**Plan items:** #3, #5 (logging-only follow-up; no behaviour change)

Fixed the review Round 1 MAJOR finding: both `on Object` catch blocks around the
audio probe/extract flow silently swallowed every exception with zero logging —
the exact pattern that already hid the `createTemp` bug (handoff #2) for an
unknown amount of time, since the mocked test suite cannot catch a
silently-swallowed real exception.

**Files changed:**
- `lib/features/lesson/data/datasources/audio_extractor.dart`: `AudioExtractor`
  gained a `Logger` field (`AudioExtractor({Logger? logger})`, no longer
  `const` — the only call site's default changed accordingly, see below). The
  outer `on Object catch (error, stackTrace)` in `extract()` now logs
  `'Audio extraction unavailable: ${error.runtimeType}'` via `_logger.w(...)`
  with the stack trace, before returning `ExtractionFailed()` (unchanged
  fallback behaviour).
- `lib/features/lesson/data/repositories/transcription_repository_impl.dart`:
  the constructor's `AudioExtractor extractor = const AudioExtractor()`
  default became `AudioExtractor? extractor` / `_extractor = extractor ??
  AudioExtractor()` (DI call site in `lib/app/di.dart` is unaffected — it never
  passed `extractor` explicitly). The `on Object { // comment, no log }` around
  temp-dir creation + `_extractor.extract(...)` now catches `(error,
  stackTrace)` and logs `'Audio extraction unavailable:
  ${error.runtimeType}'` via `_logger.w(...)` with the stack trace, before
  falling through to the existing `ExtractionFailed` / fallback-to-full-video
  path (unchanged).

No paths, file contents or exception messages are logged in either spot —
only `runtimeType` and stack trace — per NFR6 and the review's explicit
instruction. No new exception types are caught/rethrown; this is a
logging-only change, not a behaviour change, as instructed.

**Contracts for the next agent:** unchanged — `AudioExtractor.extract(String
clipPath, Directory directory, {CancellationSignal? cancellation})` and
`TranscriptionRepository.transcribe(...)` signatures are identical to before
this fix.

**Checks:** `dart format` ✅ (2 files, 0 changed) · `flutter analyze` ✅ no
issues · `flutter test` ✅ 102 passed, 0 failed.

**Notes for code-reviewer (Round 2):** No automated test was added for these
two catch blocks specifically (per the task instruction: "no new tests per
task instruction" — only the existing 102-test suite was run). If a
regression test for the logging itself is wanted later, it would need to
inject a `Logger`/`AudioExtractor` double that throws, which the existing
mocked `AudioExtractor` test doubles do not currently support.

**Blockers / questions:** none.

## 6. code-reviewer — 2026-12-06 (Round 2)
**Status:** DONE
**Plan items:** none owned; verified the Round 1 MAJOR fix (handoff #5) and re-checked for
regressions.

Read the full diff of the fix commit (`acbec22..HEAD`, both
`lib/features/lesson/data/datasources/audio_extractor.dart` and
`lib/features/lesson/data/repositories/transcription_repository_impl.dart`) line by line, not
just the handoff summary.

**Verdict: APPROVE.** The Round 1 MAJOR (silent, unlogged `on Object` exception swallowing
around audio extraction) is fixed and closed:
- Both named catch sites now log `'Audio extraction unavailable: ${error.runtimeType}'` with
  the stack trace via the project `Logger`, matching the file's existing logging style and
  NFR6 (no paths, filenames or content logged).
- Fallback behaviour is byte-for-byte unchanged: `audio_extractor.dart`'s catch still returns
  `ExtractionFailed()`; `transcription_repository_impl.dart`'s catch still falls through to
  the same FR4 fallback with `extraction` left at its pre-declared `ExtractionFailed()`
  value. No new exception types, no new branches, no return-value changes.
- The `AudioExtractor` constructor's `const` → non-`const` change (needed to hold the new
  `Logger` field) does not break any call site: `lib/app/di.dart` never passes `extractor`
  explicitly, and no other file constructs `AudioExtractor()` directly (grep-confirmed).
- `dart format --set-exit-if-changed lib test` ✅ 111 files, 0 changed · `flutter analyze` ✅
  no issues · `flutter test` ✅ 102 passed, 0 failed — identical to the Round 1 baseline, no
  regression.

No new findings this round. The two Round 1 MINORs (dead `GlassTokens.videoBackdrop` tokens;
`home_lesson_entry.dart` inlined instead of split out) remain open at the author's discretion,
non-blocking, as already recorded. Full detail in `docs/tasks/TASK-006/review.md` (Round 2).

**Checks:** `dart format` ✅ · `flutter analyze` ✅ no issues · `flutter test` ✅ 102 passed

**Notes for pr-creator:** no change from Round 1's note — this branch can proceed to a PR as
is; mention that plan item #17's manual device matrix is partial (iOS simulator only, no
Android), per the task's own disclosed-limitation handling (not a merge blocker).

**Blockers / questions:** none.
