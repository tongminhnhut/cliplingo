# features/clip_import/

Lets the user pick one local video, preview it, and confirm it (TASK-001).

- `domain/`: `ImportedClip`, supported formats and limits (`supported_clip_formats.dart`), and the `ClipImportRepository` interface. Pure Dart + `equatable`.
- `data/`: `ClipPickerSource` (the only file that imports `file_picker`), `PickedVideoFile`, and `ClipImportRepositoryImpl` (validation plus mapping to `Result`, never throws).
- `presentation/`: `ClipImportCubit`/`ClipImportState` (no Flutter or `video_player` imports), `ClipImportPage` + `ClipImportView`, and `widgets/` (the preview player owns the `VideoPlayerController`).

Decisions: `docs/adr/0002-local-clip-picking-and-playback.md`.
