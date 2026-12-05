# Plan — TASK-001

Package name: `cliplingo` (imports `package:cliplingo/...`). Feature module: `lib/features/clip_import/`.

## Work items
| # | Tag | Item | Owner agent | Depends on | Parallel? | Covers AC | Status |
|---|---|---|---|---|---|---|---|
| 1 | ARCH | **Packages & tooling.** `flutter pub add flutter_bloc bloc equatable get_it go_router intl logger file_picker video_player` + `flutter pub add flutter_localizations --sdk=flutter`. Dev: `flutter pub add --dev bloc_test mocktail very_good_analysis` (Q1 resolved: yes; remove `flutter_lints`). Do not hand-write versions. Set `flutter: generate: true`, add `l10n.yaml` (arb dir `lib/l10n/arb`, template `app_en.arb`), seed `app_en.arb` + `app_vi.arb` with generic error keys. Update `analysis_options.yaml` (exclude `**/*.g.dart`). Add `config/dev.example.json` (`{}` or `{"ENV":"dev"}`). Dio/json_serializable/build_runner/secure_storage are deferred (spec A7). | architect | – | no | AC14 | DONE |
| 2 | ARCH | **Core foundations.** From `core-templates.md`: `core/error/result.dart`, `core/error/failure.dart` (template failures **plus** the local-file failures in "Interfaces" below, including `ClipExceedsLimitFailure`), `core/error/failure_message.dart` (exhaustive switch incl. new failures), `core/config/app_config.dart`, `core/l10n/l10n.dart`, `core/theme/app_theme.dart`, `core/widgets/{error_view,empty_view,loading_view,coming_soon_page}.dart`. | architect | 1 | no | AC8–AC11, AC15, AC16 | DONE |
| 3 | ARCH | **App shell & test harness.** `app/app.dart` (MaterialApp.router, l10n delegates, `supportedLocales` en/vi), `app/router.dart` (routes `/` → `ClipImportPage`, `/clip/next` → `ComingSoonPage` reading `ImportedClip` from `extra`), `app/di.dart` (`configureDependencies()`), `app/bootstrap.dart`, rewrite `lib/main.dart` to call `bootstrap()`. `test/helpers/pump_app.dart`. ADR `docs/adr/0001-flutter-architecture.md`. | architect | 2 | no | AC1, AC12 | DONE |
| 4 | ARCH | **`clip_import` feature skeleton.** Create the files listed in "Interfaces": entity, `supported_clip_formats.dart` (extensions + limits), repository interface, `ClipPickerSource` + `ClipImportRepositoryImpl` (methods throw `UnimplementedError`), empty Cubit/State, `ClipImportPage` stub. DI: `ClipPickerSource` + `ClipImportRepository` as lazy singletons, `ClipImportCubit` as factory. Platform setup: `ios/Runner/Info.plist` usage descriptions required by `file_picker` README (at least `NSPhotoLibraryUsageDescription`). `AndroidManifest.xml` only if the package README requires it. ADR `docs/adr/0002-local-clip-picking-and-playback.md` covering: file_picker + video_player (Q2 resolved), cancel = `Ok(null)`, the controller lives in the widget layer, and the split limit check (size in the repository, duration in the Cubit after player init). Run `flutter analyze` + `flutter test`. | architect | 3 | no | – | DONE |
| 5 | API | **Data layer.** `ClipPickerSource.pickVideo()` wraps `FilePicker.platform.pickFiles(type: FileType.video, allowMultiple: false, withData: false)` and returns `PickedVideoFile?` (plain data class in `data/models/picked_video_file.dart`, so the repository is testable without the plugin). `ClipImportRepositoryImpl.pickClip()` checks, in this order:<br>1. Cancel → `Ok(null)`.<br>2. Null path or size 0 → `Err(UnreadableClipFailure())`.<br>3. Extension not in `supportedClipExtensions` → `Err(UnsupportedClipFailure())`. Case-insensitive; fall back to parsing `name` when `extension` is null.<br>4. `size > maxClipSizeBytes` → `Err(ClipExceedsLimitFailure())`.<br>5. `PlatformException` with permission codes (`read_external_storage_denied`, `photo_access_denied`, or any code containing `denied`) → `Err(MediaPermissionDeniedFailure())`.<br>6. Any other exception → `Err(UnknownFailure())`.<br>Never throws. Unit tests in `test/features/clip_import/data/repositories/clip_import_repository_impl_test.dart` with a mocked `ClipPickerSource`, including the size boundary (exactly `maxClipSizeBytes` → Ok, +1 byte → Err). | api-developer | 4 | yes (with 6, 7) | AC2, AC5, AC8, AC9, AC10, AC15, AC16 | DONE |
| 6 | LOGIC | **Cubit + State.** Implement `ClipImportCubit` / `ClipImportState` per "Interfaces": `pickClip()` (re-entry guard while `picking`; cancel restores previous status, clip and duration; success replaces clip and clears duration; failure keeps the previous clip in state but sets `status: failure`), `previewLoaded(Duration)` (duration check against `maxClipDuration`), `previewFailed()`, `confirm()` (only when `status == selected && clip != null && duration != null`), `confirmationHandled()`. `if (isClosed) return;` after await. `bloc_test` for every method: success, failure, cancel (with and without a previous clip), guard, and the duration boundary (exactly 3:00 → ok, 3:00.001 → `ClipExceedsLimitFailure`). | logic-developer | 4 | yes (with 5, 7) | AC1–AC3, AC5–AC13, AC15, AC16 | DONE |
| 7 | UI | **Import screen.** `ClipImportPage` (BlocProvider from `getIt`) + `ClipImportView` with an exhaustive `switch` on `status`: initial → `ClipImportEmpty`; picking → `LoadingView`; selected/confirmed → `ClipPreviewPlayer` + `ClipInfoCard` + `ClipImportActions`; failure → `ErrorView(failure.toMessage(l10n))` whose retry calls `pickClip()`, labelled "Try again", or "Choose another" when the failure is `UnplayableClipFailure`. Wire the player's `onInitialized` to `cubit.previewLoaded`. Pass `showVideo: state.duration != null`. "Use this clip" is disabled while `state.duration == null`. `ClipInfoCard` shows the duration from `state.duration`. `BlocListener` (listenWhen status → confirmed): pause, `await context.push('/clip/next', extra: clip)`, then `cubit.confirmationHandled()`. All ARB keys in en + vi. Widget tests with a mocked cubit (`MockCubit`) for every status, including `ClipExceedsLimitFailure`. | ui-developer | 4 (interfaces only) | yes (with 5, 6) | AC1–AC3, AC5–AC16 | DONE |
| 8 | UI | **Preview player widget.** `ClipPreviewPlayer(clip, showVideo, onInitialized, onInitFailed, controllerFactory)`: creates a `VideoPlayerController` via the injected `VideoControllerFactory` (default `(path) => VideoPlayerController.file(File(path))`). Recreate on `didUpdateWidget` when `clip.path` changes and dispose the old one. Dispose in `dispose()`. Pause on `AppLifecycleState.paused`/`inactive`. After a successful init it calls `onInitialized(controller.value.duration)` exactly once per clip. While `showVideo` is false, or until initialized, it shows only a spinner. After that it shows `AspectRatio(controller.value.aspectRatio)` + play/pause (Semantics label by state) + `VideoProgressIndicator(allowScrubbing: true)` + position/duration text. Init error → `onInitFailed()` (View wires it to `cubit.previewFailed`). Also exposes a way for the View to pause before navigating (e.g. a `ClipPreviewPlayerController`/`GlobalKey` or pausing in `deactivate`). Widget tests with a fake controller. | ui-developer | 7 | no (same owner as 7) | AC4, AC7, AC11, AC12, AC16 | DONE |
| 9 | TEST | **Gap tests.** `failure_message_test.dart` (every `Failure` maps to a non-empty string in en + vi), `router_test.dart` (`/` renders `ClipImportPage`; `/clip/next` renders `ComingSoonPage` with extra), `app_test.dart` smoke (app boots to the Import screen with DI test overrides), and a page-level flow test: mocked repository → pick → selected → confirm → ComingSoonPage → back → same clip (AC12, AC13). Check that coverage of `lib/features/clip_import` is ≥ 80%. Record the manual device checklist results in handoff. | test-engineer | 5–8 | no | all | DONE |
| 10 | UI | **Bug fix: overflow in the selected-clip layout.** `ClipImportSelected`'s `Column([Expanded(ClipPreviewPlayer), ClipInfoCard, ClipImportActions])` relied on an unbounded `Expanded` around the player; once the real player initialized (16:9 + controls) this overflowed (`RenderFlex overflowed`) on wide/short viewports (landscape, tablets, the default 800x600 test surface) — see handoff.md #9's `skip: true` repro. Fixed by removing the `Expanded` and wrapping the column (`mainAxisSize: min`) in a `SingleChildScrollView`, so the player keeps its aspect ratio (NFR6) and the screen scrolls instead of crashing outside the primary portrait orientation. Un-skipped the repro test in `clip_import_flow_test.dart`. | ui-developer | 9 | no | NFR5, NFR6 | DONE |
| 11 | ARCH | **Review M2: single source of truth for route paths.** Move `AppRoutes` from `app/router.dart` into the leaf file `app/app_routes.dart`, which imports no pages or features. `router.dart` imports and re-exports it, and uses `AppRoutes.clipNextSegment` for the nested `GoRoute`. `clip_import_page.dart` imports `app_routes.dart` and pushes `AppRoutes.clipNext`. The duplicated `_clipNextRoute` and its wrong comment are removed. | architect | 12 (review) | yes | AC12 | DONE |
| 12 | API | **Review M3 (part): brittle `Err`/`Ok` `==` assertions in repository tests.** `clip_import_repository_impl_test.dart` compared `Result`/`Err`/`Ok` values with `expect(result, const Err<ImportedClip?>(...))` / `const Ok<ImportedClip?>(null)`. These sealed types have no `Equatable`/`==` override by design, so the assertions only passed by incidental `const` canonicalization — fragile if the production code stops being `const` (e.g. a `Failure` gains a field). Replaced every such assertion with `isA<Err<ImportedClip?>>().having((e) => e.failure, 'failure', const XFailure())` (or `okValue(result)` for the `Ok(null)` cancel case), matching `order_repository_impl_test.dart` in the `unit-testing` skill's `examples.md`. Only the repository test file was touched; the other M3 sub-items (view-test gaps, pause-before-navigate) remain open for test-engineer. | api-developer | 5 | yes | — (test robustness only) | DONE |
| 14 | TEST | **Review M3 (remaining part): view/flow-test gaps.** `clip_import_view_test.dart`: strengthened the `UnplayableClipFailure` retry-label assertion from `isNotNull` to the actual "Choose another" text (+ tap -> `pickClip()`); added a `ClipExceedsLimitFailure` case (error text + "Try again" + no player/no "Use this clip"); added a `Locale('vi')` case on the empty state (AC14). `clip_import_flow_test.dart`: the fake `VideoPlayerPlatform` now records `pause(playerId)` calls; a new test taps play then "Use this clip" and asserts the pause-call count increases on confirm (AC12, NFR3). No production code touched. | test-engineer | 9, 16 | no | AC12, AC14, NFR3 | DONE |
| 13 | UI | **Review M1: scrub bar tap target below 48px (NFR5).** `ClipPlaybackControls`' `VideoProgressIndicator(controller, allowScrubbing: true)` used the default `padding: EdgeInsets.only(top: 5)`, giving a ~9px draggable area (the plugin's `VideoScrubber` sizes its hit/drag region from this padding). Added `padding: const EdgeInsets.symmetric(vertical: Spacing.s24)` (48px total, plus the thin bar itself), so the tap/drag target meets `Spacing.minTapTarget` while the visual bar stays thin. No other widget renders a `VideoProgressIndicator`. | ui-developer | 12 (review) | yes | NFR5 | DONE |

Status values: `TODO` · `IN PROGRESS` · `DONE` · `PARTIAL` · `BLOCKED`. Each agent updates only its own rows.

Parallelism: after item 4 lands, items 5, 6 and 7 can start in parallel against the interfaces below. Item 8 follows item 7 (same agent). Item 9 runs last.

## Interfaces agreed between layers
```dart
// ---- lib/core/error/failure.dart (additions to the template sealed class) ----
final class MediaPermissionDeniedFailure extends Failure { const MediaPermissionDeniedFailure(); }
final class UnsupportedClipFailure extends Failure { const UnsupportedClipFailure(); }
final class UnreadableClipFailure extends Failure { const UnreadableClipFailure(); }   // null path / 0 bytes
final class UnplayableClipFailure extends Failure { const UnplayableClipFailure(); }   // player init failed
final class ClipExceedsLimitFailure extends Failure { const ClipExceedsLimitFailure(); } // > 200 MB or > 3 min
// UnknownFailure already exists in the template.

// ---- lib/features/clip_import/domain/entities/imported_clip.dart ----
final class ImportedClip extends Equatable {
  const ImportedClip({
    required this.path,       // absolute local path (file_picker cache copy)
    required this.name,       // display file name, e.g. "episode1.mp4"
    required this.sizeBytes,
    required this.extension,  // lower-case, no dot: "mp4"
  });
  final String path;
  final String name;
  final int sizeBytes;
  final String extension;
  @override
  List<Object?> get props => [path, name, sizeBytes, extension];
}

// ---- lib/features/clip_import/domain/entities/supported_clip_formats.dart ----
const Set<String> supportedClipExtensions = {'mp4', 'mov', 'm4v'};
const int maxClipSizeBytes = 200 * 1024 * 1024;          // inclusive; checked in repository
const Duration maxClipDuration = Duration(minutes: 3);   // inclusive; checked in cubit

// ---- lib/features/clip_import/domain/repositories/clip_import_repository.dart ----
abstract interface class ClipImportRepository {
  /// Opens the system picker for one video.
  /// Ok(null)  -> user cancelled
  /// Ok(clip)  -> valid supported clip within the size limit (duration not yet known)
  /// Err(...)  -> MediaPermissionDeniedFailure | UnsupportedClipFailure
  ///              | UnreadableClipFailure | ClipExceedsLimitFailure (size)
  ///              | UnknownFailure
  Future<Result<ImportedClip?>> pickClip();
}

// ---- lib/features/clip_import/data/models/picked_video_file.dart ----
final class PickedVideoFile {
  const PickedVideoFile({required this.path, required this.name, required this.size, this.extension});
  final String? path;
  final String name;
  final int size;
  final String? extension;
}

// ---- lib/features/clip_import/data/datasources/clip_picker_source.dart ----
class ClipPickerSource {
  /// Returns null on cancel. May throw PlatformException.
  Future<PickedVideoFile?> pickVideo();
}

// ---- lib/features/clip_import/presentation/cubit/clip_import_state.dart ----
enum ClipImportStatus { initial, picking, selected, failure, confirmed }

final class ClipImportState extends Equatable {
  const ClipImportState({
    this.status = ClipImportStatus.initial,
    this.clip,          // currently selected clip (kept on cancel; kept on pick failure)
    this.duration,      // set by previewLoaded once within limit; null = not yet verified
    this.failure,       // non-null only when status == failure
  });
  final ClipImportStatus status;
  final ImportedClip? clip;
  final Duration? duration;
  final Failure? failure;
  ClipImportState copyWith({
    ClipImportStatus? status,
    ImportedClip? Function()? clip,
    Duration? Function()? duration,
    Failure? Function()? failure,
  });
}

// ---- lib/features/clip_import/presentation/cubit/clip_import_cubit.dart ----
class ClipImportCubit extends Cubit<ClipImportState> {
  ClipImportCubit(ClipImportRepository repository);

  /// Ignored while status == picking.
  /// picking -> Ok(null): restore status (selected if clip != null, else initial), failure cleared, duration kept
  ///         -> Ok(clip): status selected, clip replaced, duration cleared, failure cleared
  ///         -> Err(f):   status failure, failure = f, clip unchanged
  Future<void> pickClip();

  /// Called by UI when the player has initialized the current clip.
  /// Ignored unless status == selected && clip != null.
  /// duration <= maxClipDuration -> duration set (video shown, confirm enabled)
  /// duration >  maxClipDuration -> status failure, failure = ClipExceedsLimitFailure,
  ///                                clip and duration cleared
  void previewLoaded(Duration duration);

  /// Called by UI when the video player fails to initialize the current clip.
  /// status failure, failure = UnplayableClipFailure, clip and duration cleared.
  void previewFailed();

  /// Only when status == selected && clip != null && duration != null -> status confirmed.
  void confirm();

  /// Called by UI after returning from the next-step route.
  /// confirmed -> selected.
  void confirmationHandled();
}

// ---- lib/features/clip_import/presentation/widgets/clip_preview_player.dart ----
typedef VideoControllerFactory = VideoPlayerController Function(String path);
// ClipPreviewPlayer({required ImportedClip clip, required bool showVideo,
//   required ValueChanged<Duration> onInitialized, required VoidCallback onInitFailed,
//   VideoControllerFactory? controllerFactory})

// ---- routes (lib/app/router.dart) ----
// '/'           -> ClipImportPage
// '/clip/next'  -> ComingSoonPage(clip: state.extra as ImportedClip?)  // placeholder for TASK-002
```

ARB keys (minimum, en + vi): `clipImportTitle`, `clipImportEmptyMessage`, `clipImportChooseButton`, `clipImportChooseAnotherButton`, `clipImportUseButton`, `clipImportPlay`, `clipImportPause`, `clipImportFileSize`, `clipImportDuration`, `errorMediaPermissionDenied`, `errorUnsupportedClip`, `errorUnreadableClip`, `errorUnplayableClip`, `errorClipExceedsLimit` (should mention both limits, e.g. "max 3 minutes and 200 MB"), `errorGeneric`, `actionTryAgain`, `comingSoonTitle`, `comingSoonMessage`. Also add the template's generic network error keys so `failure_message.dart` compiles.

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| `file_picker` copies large or iCloud videos into the cache before returning, so the call can take many seconds | UI looks frozen; double taps | Show the `picking` loading state for the whole await (FR3). Re-entry guard in the Cubit (AC3) |
| Cache copies accumulate (file_picker temp files) | Disk usage grows | Accept for now. Note in ADR-0002 and plan cleanup (`FilePicker.platform.clearTemporaryFiles()`) when the pipeline finishes in a later task |
| Permission-denied error codes differ by platform and package version | AC10 path not hit, or a generic error is shown instead | Map by `PlatformException.code` with a broad "denied" match, plus a unit test per known code. Verify manually on Android. On iOS 14+ the picker (PHPicker) usually needs no Photos permission, so this path may never trigger there (see spec AC10 note) |
| `video_player` cannot run in widget tests (platform channel) | Untestable UI | Inject `VideoControllerFactory`. Tests pass a fake/mocked controller. View tests stub the player widget |
| Codec support differs (HEVC `.mov` on older Android, etc.) | Clip passes the extension check but cannot play | `UnplayableClipFailure` path (AC11). Q4 for the format list |
| Duration is unknown until the player initializes (`file_picker` gives no duration) | Over-limit clip briefly loads, or a user could confirm before the check | Video stays hidden behind a spinner (`showVideo: false`) and "Use this clip" stays disabled until `previewLoaded` sets `state.duration`. `confirm()` also guards on `duration != null`. If an unplayable file never reports a duration, it goes down the `previewFailed` path (AC11) |
| Over-size files (> 200 MB) are still fully copied by `file_picker` before the size check can reject them | Slow pick followed by an error | Accept for this task (the loading state covers the wait). The error copy states the limits so the user picks a smaller clip next time |
| Unit ambiguity: "200 MB" decimal vs binary | Off-by-~10 MB disagreement between QA and code | Use `200 * 1024 * 1024` (spec A3), a single constant, and test the boundary |
| Switching to `very_good_analysis` raises many lints on generated or scaffold code | Slows ARCH items | Done in ARCH-1 before any feature code. Exclude generated files |
| `GoRouter.extra` is lost on state restoration or deep links | Next screen gets null clip | `ComingSoonPage` handles null. Q5 to decide on a session repository before TASK-002 |
| VideoPlayerController leaks when re-picking | Memory/audio keeps playing | `didUpdateWidget` dispose + widget test for AC7 |

## Verification
- Commands to run: `flutter pub get`, `flutter gen-l10n`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter test`, `flutter test --coverage`, `flutter build apk --debug --dart-define-from-file=config/dev.json` (copy `config/dev.example.json` → `config/dev.json` first)
- Manual checks (Android device/emulator and iOS simulator/device):
  1. Fresh launch shows the empty state (AC1).
  2. Pick an `.mp4` from Gallery/Photos: player, name and size are shown. Play/pause/seek work (AC2, AC4).
  3. Open the picker and cancel, both with no clip and with a clip selected (AC5, AC6).
  4. "Choose another" with a different clip: old audio stops and the new clip is shown (AC7).
  5. On Android, pick a non-video or `.mkv` via the Files tab, if the picker allows it (AC8).
  6. Deny media/storage access, then pick (AC10). Verify on Android. On iOS (Settings → Photos access "None") this may not trigger on iOS 14+: the picker usually just opens, which is acceptable.
  7. Pick a corrupt `.mp4` (e.g. a renamed text file) (AC11).
  8. "Use this clip" → "Coming soon" screen → back → same clip → confirm again (AC12, AC13).
  9. Switch the device language to Vietnamese and repeat steps 1, 2 and 7 (AC14).
  10. Background the app while playing: playback pauses (NFR3).
  11. Pick a clip longer than 3 minutes (under 200 MB), then a file larger than 200 MB: the "too long or too large" error is shown with "Try again", and no video is shown (AC16).
