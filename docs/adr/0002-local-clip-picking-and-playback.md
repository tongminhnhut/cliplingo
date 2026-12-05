# ADR-0002: Local clip picking and playback

- **Date:** 2026-12-05
- **Status:** Accepted
- **Task:** TASK-001 (plan item #4)

## Context
The first feature lets a learner pick one local video, preview it, and confirm it, entirely offline. We need a picker, a player, a clear split of responsibilities between data, Cubit and widgets, and a way to enforce the limits (≤ 200 MB, ≤ 3 min) when the picker reports size but not duration.

## Decision
1. **Packages:** `file_picker` (^13.4) for picking (spec Q2) and the official `video_player` (^2.11) for preview.
   - file_picker 13 has a **static** API: `FilePicker.pickFile(type: FileType.video)` returns `PlatformFile?` (null on cancel). `FilePicker.platform` and `withData` no longer exist. Bytes are never loaded unless `readAsBytes()` is called, so NFR1 (no in-memory file) holds by default.
   - `PlatformFile` exposes `name`, `extension`, `path` (null when not a local `file:` URI), `lengthSync()` and `length()`.
2. **Plugin isolation:** only `ClipPickerSource` imports `file_picker`. It converts the result into the plain `PickedVideoFile` model, so `ClipImportRepositoryImpl` can be unit-tested with a mocked source.
3. **Cancel is not an error:** the repository returns `Ok(null)` on cancel. The Cubit restores the previous state.
4. **The controller lives in the widget layer:** `ClipPreviewPlayer` creates and disposes the `VideoPlayerController`. It is injected through a `VideoControllerFactory` so tests can fake it. The Cubit never imports Flutter or `video_player`. It only receives `previewLoaded(Duration)` and `previewFailed()`.
5. **Split limit check:**
   - **Size** is checked in `ClipImportRepositoryImpl.pickClip()`, using the size the picker reports.
   - **Duration** is checked in `ClipImportCubit.previewLoaded(Duration)`, once the player has initialized. Until then the video stays hidden and "Use this clip" stays disabled (`state.duration == null`). Both checks produce `ClipExceedsLimitFailure`. The limits are inclusive constants in `domain/entities/supported_clip_formats.dart`.
6. **Passing the clip on:** the confirmed `ImportedClip` goes to `/clip/next` as `GoRouter` `extra`. The temporary `ComingSoonPage` (in `core/widgets`) accepts `ImportedClip?` and handles null. This is the only `core` → `features` import. It is accepted because the page is a placeholder that TASK-002 deletes. Spec Q5 (route `extra` or a shared session repository) is still open for TASK-002.
7. **Platform setup:**
   - **iOS deployment target raised from 13.0 to 14.0** (Xcode project and `ios/Podfile`). `file_picker_darwin` requires iOS 14 (`PHPickerViewController`), both in its podspec and in its `Package.swift`. This changes spec NFR6 ("iOS 13.0+").
   - `NSPhotoLibraryUsageDescription` added to `Info.plist` (plan item #4). PHPicker does not strictly need it, but it is harmless and covers photo-library fallbacks.
   - Android: no manifest change. The plugin merges its own `<queries>` and uses SAF / Photo Picker, which need no storage permission.

## Consequences
- The repository, Cubit and View can be built and tested in parallel against fixed interfaces.
- iOS 13 devices are no longer supported. Their share is negligible in 2026, but the principal developer must confirm this against NFR6.
- An over-limit duration is only detected after the player initializes, so a long clip is briefly loaded, though never shown.
- `file_picker` copies picked media into the app cache. Those copies accumulate. A later task should call `FilePicker.clearTemporaryFiles()` when the pipeline is done with a clip.
- Permission-denied `PlatformException` codes vary by platform and version. The repository maps any code containing `denied` (plus known codes) to `MediaPermissionDeniedFailure`.

## Alternatives considered
- **`image_picker` (`pickVideo`):** gallery only, with less control over extensions and size. It was rejected in Q2.
- **Pinning `file_picker` < 11 to keep iOS 13:** this would keep an old API and miss fixes, so it was rejected.
- **A media-metadata package to read duration in the repository:** it would duplicate the work the player already does on init, and add a dependency.
- **A controller inside the Cubit:** it would break the "no Flutter in Cubits" rule and make the Cubit untestable.
