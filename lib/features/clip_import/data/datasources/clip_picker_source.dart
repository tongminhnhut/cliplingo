import 'package:cliplingo/features/clip_import/data/models/picked_video_file.dart';
import 'package:file_picker/file_picker.dart';

/// Thin wrapper over the `file_picker` plugin. No validation here.
class ClipPickerSource {
  const ClipPickerSource();

  /// Opens the system picker for a single video.
  ///
  /// Returns null on cancel. May throw `PlatformException`.
  Future<PickedVideoFile?> pickVideo() async {
    final file = await FilePicker.pickFile(type: FileType.video);
    if (file == null) {
      return null;
    }

    // `lengthSync()` is free (no I/O) when the platform already reported the
    // size; `length()` is the I/O fallback. Never call `readAsBytes()` (NFR1).
    final size = file.lengthSync() ?? await file.length() ?? 0;

    return PickedVideoFile(
      path: file.path,
      name: file.name,
      size: size,
      extension: file.extension,
    );
  }
}
