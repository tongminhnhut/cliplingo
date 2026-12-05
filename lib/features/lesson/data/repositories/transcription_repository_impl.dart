import 'dart:async';
import 'dart:io';

import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/core/network/dio_error_mapper.dart';
import 'package:cliplingo/features/lesson/data/datasources/transcription_api.dart';
import 'package:cliplingo/features/lesson/data/models/transcription_response_dto.dart';
import 'package:cliplingo/features/lesson/domain/entities/timed_transcript.dart';
import 'package:cliplingo/features/lesson/domain/repositories/transcription_repository.dart';
import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

/// Clip extension (lower-case, no dot) -> extension used for the multipart
/// upload filename (TASK-004 spec FR13, A4). mov/m4v are ISO-BMFF like mp4
/// and are uploaded byte-for-byte with a `.mp4` name (pending spec Q2).
/// Any extension not in this map -> `UnsupportedTranscriptionFormatFailure`
/// with no upload.
const Map<String, String> kTranscriptionUploadExtensions = {
  'mp4': 'mp4',
  'webm': 'webm',
  'mov': 'mp4',
  'm4v': 'mp4',
};

/// Client-side upload limit (spec A7): 25 MB, decimal, conservative.
const int kMaxTranscriptionFileBytes = 25 * 1000 * 1000;

/// Pre-checks (file exists, extension, size, already cancelled) run without
/// any network call; then the upload runs inside a guard that maps every
/// error to a `Failure`. Never throws.
class TranscriptionRepositoryImpl implements TranscriptionRepository {
  TranscriptionRepositoryImpl(
    this._api, {
    bool Function(String path)? fileExists,
    int Function(String path)? fileSize,
    Logger? logger,
  }) : _fileExists = fileExists ?? _defaultFileExists,
       _fileSize = fileSize ?? _defaultFileSize,
       _logger = logger ?? Logger();

  final TranscriptionApi _api;
  final bool Function(String path) _fileExists;
  final int Function(String path) _fileSize;
  final Logger _logger;

  static bool _defaultFileExists(String path) => File(path).existsSync();

  static int _defaultFileSize(String path) => File(path).lengthSync();

  @override
  Future<Result<TimedTranscript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
  }) async {
    if (!_fileExists(clipPath)) {
      return const Err(ClipNotFoundFailure());
    }
    if (!kTranscriptionUploadExtensions.containsKey(_extensionOf(clipPath))) {
      return const Err(UnsupportedTranscriptionFormatFailure());
    }
    if (_fileSize(clipPath) > kMaxTranscriptionFileBytes) {
      return const Err(ClipTooLargeFailure());
    }
    if (cancellation != null && cancellation.isCancelled) {
      return const Err(UnknownFailure());
    }

    final cancelToken = CancelToken();
    final cancelSubscription = cancellation?.whenCancelled.then(
      (_) => cancelToken.cancel(),
    );
    unawaited(cancelSubscription);

    return _guard(() async {
      final dto = await _api.transcribe(
        clipPath,
        uploadFileName: _uploadFileNameFor(clipPath),
        cancelToken: cancelToken,
      );
      return dto.toEntity();
    });
  }

  /// The original basename for `mp4`/`webm` (spec FR13); for `mov`/`m4v`
  /// the same basename with its extension replaced by
  /// `<basename without ext>.<kTranscriptionUploadExtensions[ext]>`, bytes
  /// untouched.
  static String _uploadFileNameFor(String path) {
    final basename = path.split(Platform.pathSeparator).last;
    final ext = _extensionOf(path);
    final uploadExt = kTranscriptionUploadExtensions[ext] ?? ext;
    if (uploadExt == ext) return basename;
    final dotIndex = basename.lastIndexOf('.');
    final nameWithoutExt = dotIndex == -1
        ? basename
        : basename.substring(0, dotIndex);
    return '$nameWithoutExt.$uploadExt';
  }

  static String _extensionOf(String path) {
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == path.length - 1) return '';
    return path.substring(dotIndex + 1).toLowerCase();
  }

  Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on DioException catch (e) {
      final response = e.response;
      if (response != null) {
        switch (response.statusCode) {
          case 413:
            return const Err(ClipTooLargeFailure());
          case 415:
            return const Err(UnsupportedTranscriptionFormatFailure());
          case 400:
            if (_mentionsFileFormat(response.data)) {
              return const Err(UnsupportedTranscriptionFormatFailure());
            }
        }
      }
      return Err(mapDioException(e));
    } on Object catch (e, s) {
      // Parse errors (TypeError, FormatException, CheckedFromJsonException)
      // and anything else land here. Never log the body, path, text or key.
      _logger.e(
        'TranscriptionRepository error: ${e.runtimeType}',
        stackTrace: s,
      );
      return const Err(UnknownFailure());
    }
  }

  static bool _mentionsFileFormat(Object? data) {
    if (data is! Map) return false;
    final error = data['error'];
    if (error is! Map) return false;
    final message = error['message'];
    if (message is! String) return false;
    return message.toLowerCase().contains('file format');
  }
}
