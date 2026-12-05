import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/clip_import/data/datasources/clip_picker_source.dart';
import 'package:cliplingo/features/clip_import/data/models/picked_video_file.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/domain/entities/supported_clip_formats.dart';
import 'package:cliplingo/features/clip_import/domain/repositories/clip_import_repository.dart';
import 'package:flutter/services.dart';

class ClipImportRepositoryImpl implements ClipImportRepository {
  ClipImportRepositoryImpl(this._source);

  final ClipPickerSource _source;

  @override
  Future<Result<ImportedClip?>> pickClip() async {
    try {
      final picked = await _source.pickVideo();
      if (picked == null) {
        return const Ok(null);
      }

      final path = picked.path;
      if (path == null || picked.size == 0) {
        return const Err(UnreadableClipFailure());
      }

      final extension = _resolveExtension(picked);
      if (extension == null || !supportedClipExtensions.contains(extension)) {
        return const Err(UnsupportedClipFailure());
      }

      if (picked.size > maxClipSizeBytes) {
        return const Err(ClipExceedsLimitFailure());
      }

      return Ok(
        ImportedClip(
          path: path,
          name: picked.name,
          sizeBytes: picked.size,
          extension: extension,
        ),
      );
    } on PlatformException catch (error) {
      if (_isPermissionDenied(error.code)) {
        return const Err(MediaPermissionDeniedFailure());
      }
      return const Err(UnknownFailure());
    } on Object catch (_) {
      // Catches non-`Exception` errors too (e.g. a stray `TypeError`), so
      // this repository never throws to the Cubit (NFR7).
      return const Err(UnknownFailure());
    }
  }

  /// Lower-cases the picker's extension, falling back to parsing
  /// [PickedVideoFile.name] when the picker reported none.
  String? _resolveExtension(PickedVideoFile file) {
    final raw = file.extension ?? _extensionFromName(file.name);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return raw.toLowerCase();
  }

  String? _extensionFromName(String name) {
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex <= 0 || dotIndex == name.length - 1) {
      return null;
    }
    return name.substring(dotIndex + 1);
  }

  bool _isPermissionDenied(String code) =>
      code.toLowerCase().contains('denied');
}
