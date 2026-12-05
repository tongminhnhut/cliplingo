import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';

abstract interface class ClipImportRepository {
  /// Opens the system picker for one video.
  ///
  /// - `Ok(null)`: the user cancelled.
  /// - `Ok(clip)`: a valid, supported clip within the size limit (duration
  ///   not yet known).
  /// - `Err(...)`: `MediaPermissionDeniedFailure` | `UnsupportedClipFailure`
  ///   | `UnreadableClipFailure` | `ClipExceedsLimitFailure` (size)
  ///   | `UnknownFailure`.
  ///
  /// Never throws.
  Future<Result<ImportedClip?>> pickClip();
}
