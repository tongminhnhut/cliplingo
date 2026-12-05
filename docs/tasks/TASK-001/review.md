# Review — feature/TASK-001-import-clip-player
Round: 1

**Scope:** 9 tracked files changed (+611/−35, mostly `pubspec.lock`) plus 52 new untracked source/test/config files (~3,080 lines) under `lib/`, `test/`, `config/`, `ios/Podfile`, `l10n.yaml`. Base: `main`.
**Checks:** format ✅ (47 files, 0 changed) · analyze ✅ (No issues found) · tests ✅ (98 passed, 0 failed, 0 skipped)
**Acceptance criteria:** AC1 ✅ · AC2 ✅ · AC3 ✅ · AC4 ✅ (widget level with fake controller; not run on device) · AC5 ✅ · AC6 ✅ · AC7 ✅ · AC8 ✅ · AC9 ✅ · AC10 ✅ (repository mapping; not run on device) · AC11 ✅ · AC12 ✅ (pause call not asserted, see M3) · AC13 ✅ · AC14 ⚠️ (all keys present in en + vi; no screen-level vi test, see M3) · AC15 ✅ · AC16 ✅ (size and duration boundaries tested)

Not verified by automation: the manual device checklist in plan.md "Verification" (steps 1–11) has not been run (handoff #9, #11). Steps 6 (iOS permission) and 10 (backgrounding pauses playback) have no automated equivalent. This is a release task, not a code finding.

## Findings

No BLOCKER or MAJOR findings.

### 🟡 MINOR M1 — Scrub bar tap target is ~9 px tall (NFR5)
**Where:** lib/features/clip_import/presentation/widgets/clip_playback_controls.dart:L28
**Problem:** `VideoProgressIndicator(controller, allowScrubbing: true)` uses the default `padding: EdgeInsets.only(top: 5)`, so the scrub gesture area is the 4 px `LinearProgressIndicator` plus 5 px. NFR5 requires tap targets of at least 48x48.
**Why it matters:** Seeking (FR4) is hard to hit on a phone, and it fails the accessibility requirement.
**Fix:** In `video_player` 2.11.1 the `VideoScrubber` wraps the padded indicator, so padding enlarges the hit area:
```dart
VideoProgressIndicator(
  controller,
  allowScrubbing: true,
  padding: const EdgeInsets.symmetric(vertical: 22), // ~48 px hit area
),
```

### 🟡 MINOR M2 — Route string duplicated in the page; the stated reason does not hold
**Where:** lib/features/clip_import/presentation/pages/clip_import_page.dart:L1, L15-L18, L67
**Problem:** `_clipNextRoute = '/clip/next'` copies `AppRoutes.clipNext`. The comment says the presentation layer "does not depend on the app shell", but line 1 already imports `package:cliplingo/app/di.dart`. Dart also allows import cycles, so the cycle argument from handoff #8 does not force the copy either.
**Why it matters:** Two sources of truth for a route. When TASK-002 replaces `/clip/next`, changing only `AppRoutes` will push to a dead path. Only the test-local router would notice.
**Fix:** Move `AppRoutes` into its own file with no page imports (for example `lib/app/routes.dart`, re-exported from `router.dart`). Import it in the page, use `context.push(AppRoutes.clipNext, extra: state.clip)`, delete `_clipNextRoute`, and fix the comment.

### 🟡 MINOR M3 — Test gaps against plan #7 and the ACs
**Where:**
- test/features/clip_import/presentation/pages/clip_import_view_test.dart:L86-L100
- test/features/clip_import/presentation/pages/clip_import_view_test.dart (no `ClipExceedsLimitFailure` or `Locale('vi')` case)
- test/features/clip_import/data/repositories/clip_import_repository_impl_test.dart:L119, L134, L150, L165, L196, L228, L236 (and the permission cases)

**Problem:**
1. The `UnplayableClipFailure` test only checks `retryLabel isNotNull`. It does not check that the label is "Choose another" or that tapping it calls `pickClip()`.
2. Plan #7 asks for widget tests for every status "including `ClipExceedsLimitFailure`". There is none, and no test renders the screen in Vietnamese (AC14).
3. Nothing checks that "Use this clip" pauses the player before navigating (AC12, NFR3). `pause()` is tested alone in `clip_preview_player_test.dart`, but the `_handleConfirmed` wiring is not.
4. The repository tests compare `Err` with `==` (`expect(result, const Err<ImportedClip?>(...))`). `Result`, `Ok` and `Err` have no `==`, so these pass only because both sides are the same canonicalized `const` instance. If the production code stops using `const` (for example by adding a field or a `ServerFailure(code: e.code)`), the tests fail for the wrong reason.

**Why it matters:** A regression in the retry label, the limit message on screen, the vi copy or the pause-before-navigate behaviour would not be caught. The `Err` assertions are brittle.
**Fix:**
1. `expect(find.text('Choose another'), findsOneWidget)`, then tap `ErrorView.retryButtonKey` and `verify(() => cubit.pickClip()).called(1)`.
2. Add a `ClipExceedsLimitFailure` case that checks the en message text and that "Use this clip" is absent. Add one `pumpApp(..., locale: const Locale('vi'))` case, for example the empty state with "Chọn clip".
3. In `clip_import_flow_test.dart`, make the fake platform record `pause(playerId)` calls, then tap play, tap "Use this clip", and check that `pause` was called.
4. Use `isA<Err<ImportedClip?>>().having((e) => e.failure, 'failure', const UnreadableClipFailure())`, the pattern from `unit-testing/examples.md`.

### 🟡 MINOR M4 — iOS minimum raised to 14.0 against spec NFR6 (13.0+) and not yet signed off
**Where:** ios/Runner.xcodeproj/project.pbxproj (3 × `IPHONEOS_DEPLOYMENT_TARGET = 14.0`), ios/Podfile:L2
**Problem:** The spec requires iOS 13.0+. The architect raised it to 14.0 because `file_picker_darwin` needs PHPicker (handoff #1) and asked for confirmation. Nobody has confirmed it, and spec.md was not updated.
**Why it matters:** This is a silent change to the supported-device matrix. Note also that on iOS 14+ PHPicker needs no Photos permission, so the AC10 permission path will rarely or never fire on iOS. Manual step 6 should be adjusted to match.
**Fix:** No code change. The principal developer or task-analyst should confirm 14.0 and update NFR6 in spec.md (and manual step 6) before merge.

### ⚪ NIT N1 — Play/pause may be announced twice
**Where:** lib/features/clip_import/presentation/widgets/clip_playback_controls.dart:L33-L46
**Problem:** `Semantics(button: true, label: label)` wraps an `IconButton` that also has `tooltip: label`, which adds its own semantics label. Screen readers may read "Play, Play".
**Fix:** Keep only the `tooltip` (it already gives a state-dependent label), or add `excludeSemantics: true` to the outer `Semantics`. Check with `tester.getSemantics(find.byKey(ClipPlaybackControls.playPauseButtonKey))`.

### ⚪ NIT N2 — File size not formatted for the locale
**Where:** lib/features/clip_import/presentation/widgets/clip_info_card.dart:L53-L57
**Problem:** `toStringAsFixed(1)` always prints `12.4 MB`. Vietnamese uses `12,4 MB`.
**Fix:** `NumberFormat('0.0', Localizations.localeOf(context).toString()).format(mb)` (`intl` is already a dependency).

### ⚪ NIT N3 — `previewFailed()` has no guard, unlike `previewLoaded()`
**Where:** lib/features/clip_import/presentation/cubit/clip_import_cubit.dart:L82-L91
**Problem:** It is not reachable in a wrong state today, because the player checks `mounted`, `reported` and `identical(_controller, controller)`. It is still the only Cubit method that can wipe `clip` from any status, including `confirmed` and `picking`.
**Fix:** `if (state.status != ClipImportStatus.selected || state.clip == null) return;` plus a guard `blocTest`.

## Good things
- The duration-limit design holds together: `showVideo: duration != null`, "Use this clip" disabled until then, and `confirm()` guarded on `duration != null`. The player's `identical(_controller, controller)` and `reported` checks stop stale init callbacks from a replaced or disposed controller from reaching the Cubit.
- The repository fully meets the "never throws" contract. It catches `PlatformException` with a broad `denied` match, then `on Object`. The tests cover every validation step, the exact size boundary (200 MB passes, +1 byte fails), case-insensitive extensions and parsing the extension from the file name.
- `clip_import_flow_test.dart` swaps `VideoPlayerPlatform.instance` instead of mocking the widget. The real pick → `previewLoaded` → confirm → push → pop → `confirmationHandled` path runs end to end, and this is how the layout-overflow bug was found and is now guarded.

## Verdict: APPROVE WITH COMMENTS
No blockers or majors. M1–M3 are small and should go in before merge or into a follow-up ticket. M4 needs a product/spec sign-off, not a code change. The manual device checklist is still open for release.
