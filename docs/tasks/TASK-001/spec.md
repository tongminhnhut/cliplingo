# TASK-001: Import a clip from the device and confirm it

## Goal
A ClipLingo learner needs a way to bring in a video clip they want to learn from. This first feature lets them pick one video file from their phone, watch it in an in-app preview, and either confirm it ("Use this clip") or pick another one. Every later pipeline step (transcribe → transform → vocab → definitions) starts from this confirmed clip. This is also the first feature in the app, so the shared app foundations (core, app shell, DI, routing, l10n, test helpers) are built as part of it.

## Requirements
### Functional
- FR1: The app opens on the **Import clip** screen (route `/`). With no clip selected, it shows an empty state that explains what to do, plus a primary "Choose a clip" action.
- FR2: Tapping "Choose a clip" opens the system picker filtered to **video files**. Only **one** file can be selected.
- FR3: While the picker is open or the chosen file is being copied or prepared (this can be slow for large or iCloud videos), the screen shows a loading state. A second tap is ignored.
- FR4: After a valid video is picked, the screen shows:
  - an inline video player for that clip (play/pause, seek/progress bar, current position / total duration),
  - basic clip info: file name, size, and duration once the player has loaded,
  - a primary action **"Use this clip"** and a secondary action **"Choose another"**. "Use this clip" is enabled only after the duration has been read and checked against the limit (FR11).
- FR5: "Choose another" opens the picker again. If a new valid clip is picked, it replaces the current one: the old player is disposed and the new one is shown. If the user cancels, the current clip stays unchanged.
- FR6: Cancelling the picker (no file selected) is not an error. The screen goes back to the state it was in before the picker opened (empty state, or the previously selected clip). No error message is shown.
- FR7: If the picked file is not a supported video (by extension, see Assumptions), or its path is unavailable, or the file is empty, the screen shows a localized error message with a "Try again" action. No player is shown.
- FR8: If the platform refuses access (permission denied or restricted), the screen shows a localized "permission needed" message with a "Try again" action.
- FR9: If the file passes validation but the player cannot initialize it (corrupt file or a codec the platform cannot play), the screen shows a localized "can't play this clip" error and offers "Choose another". "Use this clip" is not available in this case.
- FR10: "Use this clip" pauses playback and navigates to a **placeholder next-step screen** (route `/clip/next`, "Coming soon"). The confirmed `ImportedClip` is passed along. Going back returns to the Import screen with the same clip still selected.
- FR11: Clips must be **≤ 200 MB** and **≤ 3 minutes** long. If either limit is exceeded, the screen shows a localized "clip too long or too large" error with "Try again", no player, and "Use this clip" is not available. The two limits are checked at different points (see Assumptions A3):
  - **Size** is checked in the repository, right after picking, using the size reported by the picker.
  - **Duration** is checked in the Cubit once the player has initialized and reported the duration. Until that check passes, the video is not shown.

### Non-functional
- NFR1 (memory): The picked file must **not** be loaded into memory (`withData: false` or equivalent). Work with the file path only.
- NFR2 (privacy): The clip never leaves the device in this task. Do not log file paths or names at info level. No analytics.
- NFR3 (lifecycle): The `VideoPlayerController` is created and disposed by the widget layer. It is disposed when the clip is replaced and when the page is disposed. Playback pauses when the app goes to the background and before navigating away.
- NFR4 (localization): All user-facing strings live in ARB files, with both `app_en.arb` and `app_vi.arb` present. No hard-coded strings in widgets.
- NFR5 (accessibility): Buttons have semantic labels. The play/pause control has a semantic label that reflects its state. Tap targets are at least 48x48.
- NFR6 (platforms): Works on Android (`flutter.minSdkVersion`) and iOS 14.0+ (`IPHONEOS_DEPLOYMENT_TARGET` and Podfile `platform :ios`). The minimum was raised from 13.0 because `file_picker` (`file_picker_darwin`, which uses PHPicker) supports iOS 14+ only. See ADR-0002. Approved by the principal developer. Portrait is the primary orientation. The player keeps the clip's aspect ratio.
- NFR7 (architecture): Follows `project-conventions`. Cubit has no Flutter/video_player imports. The repository returns `Result<T>` and never throws.
- NFR8 (offline): Fully functional without network.

### Out of scope
- Speech-to-text, scene/character transformation, vocab selection, definition generation (TASK-002+).
- Any backend/API call, upload, or Dio client usage.
- Language-pair selection UI.
- Trimming or editing the clip, multi-clip import, recording from the camera, importing from a URL.
- Persisting the selected clip across app restarts. Clip history/library.
- Web/desktop platforms.

## Acceptance criteria
- **AC1 (empty state)** — Given the app is launched for the first time, when the Import screen appears, then it shows the empty-state message and an enabled "Choose a clip" button, and no player.
- **AC2 (happy path pick)** — Given the Import screen, when the user taps "Choose a clip" and selects a supported video (e.g. `.mp4`) within the limits, then the screen shows a player for that clip, its file name and size, and the "Use this clip" and "Choose another" buttons.
- **AC3 (loading/guard)** — Given the picker has been opened, when "Choose a clip" is tapped again before the picker returns, then no second picker is opened, and the screen shows a loading indicator until the result arrives.
- **AC4 (playback)** — Given a clip is selected and the player has initialized, when the user taps play, then the video plays and the position advances. When they tap pause, playback stops. Duration is shown.
- **AC5 (cancel, nothing selected before)** — Given no clip is selected, when the user opens the picker and cancels, then the empty state is shown again with no error message.
- **AC6 (cancel, clip already selected)** — Given clip A is selected, when the user taps "Choose another" and cancels, then clip A is still shown and playable, with no error message.
- **AC7 (re-pick)** — Given clip A is selected, when the user taps "Choose another" and selects clip B, then the player shows clip B, A's controller is disposed, and the info shows B's name and size.
- **AC8 (unsupported file)** — Given the picker returns a file whose extension is not in the supported list (e.g. `clip.mkv` or `notes.txt`), when the result is processed, then a localized "unsupported file" error is shown with "Try again", and no player is shown.
- **AC9 (unreadable/no path)** — Given the picker returns a file with a null path or 0 bytes, when the result is processed, then a localized "couldn't read this file" error is shown with "Try again".
- **AC10 (permission denied)** — Given the platform reports that access to media/files is denied, when the user taps "Choose a clip", then a localized "permission needed" message is shown with "Try again", and the app does not crash.
  - Note: from iOS 14, the system picker (PHPicker) runs out of process and generally needs no Photos permission, so this path may rarely or never fire on iOS. AC10 stays: it still applies on Android and to platform edge cases (for example restricted or managed devices), and the repository mapping is covered by unit tests.
- **AC11 (player init failure)** — Given a file with a supported extension that the platform cannot decode, when the player fails to initialize, then a localized "can't play this clip" error is shown with "Choose another", and "Use this clip" is not shown.
- **AC12 (confirm)** — Given a clip is selected and playable, when the user taps "Use this clip", then playback pauses and the app navigates to the placeholder next-step screen, which receives the same `ImportedClip`.
- **AC13 (back from next step)** — Given the user is on the placeholder next-step screen, when they go back, then the Import screen shows the same clip, and tapping "Use this clip" again navigates again.
- **AC14 (localization)** — Given the device locale is Vietnamese, when any state of the Import screen is shown, then all texts are in Vietnamese. With English, they are in English.
- **AC15 (unexpected error)** — Given the picker throws an unexpected exception, when the user taps "Choose a clip", then a generic localized error is shown with "Try again".
- **AC16 (limit exceeded)** — Given a picked clip with a supported extension, when its size is > 200 MB (checked in the repository) or its duration is > 3 minutes (checked when the player reports the duration), then a localized "clip too long or too large" error is shown with "Try again", no player is shown, and "Use this clip" is not available. Boundary values are accepted: exactly 200 MB and exactly 3:00 pass.

## Affected code
The repository is a fresh `flutter create --empty` scaffold. Everything below is **new** unless marked otherwise.

| Path | Status (new/changed/reused) | Note |
|---|---|---|
| `pubspec.yaml` | changed | add runtime/dev packages (see plan ARCH-1), `flutter: generate: true` |
| `analysis_options.yaml` | changed | switch from `flutter_lints` to `very_good_analysis` (Q1 resolved). Exclude `**/*.g.dart` |
| `l10n.yaml` | new | gen-l10n config |
| `lib/l10n/arb/app_en.arb`, `lib/l10n/arb/app_vi.arb` | new | generic error strings + clip import strings |
| `lib/main.dart` | changed | currently a "Hello World" `MainApp`; becomes `bootstrap()` entry |
| `lib/app/app.dart`, `lib/app/router.dart`, `lib/app/di.dart`, `lib/app/bootstrap.dart` | new | app shell per `.claude/skills/app-architecture/core-templates.md` |
| `lib/core/error/result.dart`, `failure.dart`, `failure_message.dart` | new | add local-file failures (see plan interfaces) |
| `lib/core/config/app_config.dart` | new | minimal, reads `--dart-define-from-file` |
| `lib/core/l10n/l10n.dart` | new | `context.l10n` extension |
| `lib/core/theme/app_theme.dart` | new | Material 3 theme, spacing |
| `lib/core/widgets/` (`error_view.dart`, `empty_view.dart`, `loading_view.dart`, `coming_soon_page.dart`) | new | shared widgets. `ComingSoonPage` is the placeholder next step |
| `lib/features/clip_import/domain/entities/imported_clip.dart` | new | entity |
| `lib/features/clip_import/domain/entities/supported_clip_formats.dart` | new | supported extensions + size/duration limits |
| `lib/features/clip_import/domain/repositories/clip_import_repository.dart` | new | interface |
| `lib/features/clip_import/data/datasources/clip_picker_source.dart` | new | thin wrapper over `file_picker` (no Dio) |
| `lib/features/clip_import/data/repositories/clip_import_repository_impl.dart` | new | mapping + validation (extension, empty, size) → `Result` |
| `lib/features/clip_import/presentation/cubit/clip_import_cubit.dart` + `clip_import_state.dart` | new | Cubit + State (duration check) |
| `lib/features/clip_import/presentation/pages/clip_import_page.dart` | new | Page (provides cubit) + View |
| `lib/features/clip_import/presentation/widgets/` (`clip_preview_player.dart`, `clip_info_card.dart`, `clip_import_actions.dart`, `clip_import_empty.dart`) | new | UI pieces |
| `ios/Runner/Info.plist` | changed | usage-description keys required by the picker package |
| `android/app/src/main/AndroidManifest.xml` | changed (maybe) | only if the chosen picker requires it. `file_picker` uses SAF / Photo Picker, which needs no storage permission on recent Android |
| `config/dev.example.json` | new | committed example. `config/*.json` is git-ignored per `.gitignore` |
| `test/helpers/pump_app.dart` | new | test helper per `unit-testing` skill |
| `test/features/clip_import/...` | new | mirrored tests |
| `docs/adr/0001-flutter-architecture.md`, `docs/adr/0002-local-clip-picking-and-playback.md` | new | ADRs |

Patterns to copy: there is no existing app code. Use `.claude/skills/app-architecture/core-templates.md`, `.claude/skills/business-logic/cubit-templates.md`, `.claude/skills/ui-implementation/page-templates.md` and `.claude/skills/unit-testing/examples.md`. The package name is **`cliplingo`**, so imports are `package:cliplingo/...`, not `package:app/...` as in the templates.

## API contract (if any)
- None. There is no network call in this task. The "data source" is the platform file picker.
- Local contract (picker → repository):
  - Input: user action. Picker opened with type = video, single selection, `withData: false`.
  - Output: `null` (cancelled) or one file with `path`, `name`, `size` (bytes), `extension`. **No duration**, because `file_picker`'s `PlatformFile` does not provide it.
  - Errors: `PlatformException` (permission denied/restricted, or other) → mapped in the repository to `Failure`s (see plan).

## Design
No design mock provided. Use a simple Material 3 layout: app bar title "Import clip", body = empty state / loading / (player with 16:9 or native aspect ratio + info card) / error view, and actions pinned at the bottom.

## Assumptions
- A1: Package choice is **`file_picker`** (type video, single file) for picking and **`video_player`** (official plugin) for preview. `file_picker` was confirmed in Q2.
- A2: Supported extensions (case-insensitive): `mp4`, `mov`, `m4v` (confirmed in Q4). Anything else gives `UnsupportedClipFailure`. The list is a single constant in the domain layer so it is easy to extend.
- A3: Limits (confirmed in Q3) are `maxClipSizeBytes = 200 * 1024 * 1024` and `maxClipDuration = Duration(minutes: 3)`. Both are inclusive and live as domain constants. Both checks produce a single `ClipExceedsLimitFailure`, and the message covers both cases.
  - **Size** is checked in `ClipImportRepositoryImpl.pickClip()`, because the picker reports it.
  - **Duration** is checked in `ClipImportCubit.previewLoaded(Duration)`. `file_picker` does not report duration, and adding a separate media-metadata package just for this would duplicate the work the player already does when it initializes. The player calls `previewLoaded` as soon as it has initialized. The View does not show the video, and "Use this clip" stays disabled, until `state.duration` is set, which means the check has passed.
- A4: The confirmed clip is passed to the next route via `GoRouter` `extra` (`ImportedClip`). TASK-002 can switch to a shared in-memory session repository if needed.
- A5: "Move on" goes to a placeholder `ComingSoonPage` at `/clip/next`. TASK-002 replaces it.
- A6: Picker cancel is represented as `Ok(null)`, not as a `Failure`.
- A7: The Dio client, secure storage and interceptors are **not** scaffolded in this task, because nothing uses them yet. They are deferred to the first task that calls an API (TASK-002). `AppConfig` and `config/dev.example.json` are still created so the documented `flutter run --dart-define-from-file=config/dev.json` works.
- A8: Supported locales are `en` and `vi`. Fallback is `en`.
- A9: Generated l10n output is not committed; it is regenerated by `flutter gen-l10n`. `.gitignore` already ignores `*.g.dart`.

## Open questions
- [x] Q1: Lints. Resolved: switch to `very_good_analysis`.
- [x] Q2: Picker package. Resolved: `file_picker` with `FileType.video`.
- [x] Q3: Max duration/size. Resolved: enforce now, duration ≤ 3 min and size ≤ 200 MB (FR11, AC16, A3).
- [x] Q4: Supported formats. Resolved: `mp4/mov/m4v` as-is.
- [ ] Q5: How should TASK-002 receive the clip: route `extra` (current assumption) or a shared `ClipSession` repository that survives state restoration? Not blocking TASK-001. **Decide before TASK-002.** (owner: architect)
- [x] Q6: Copy text. Resolved: ui-developer drafts the en + vi copy.
