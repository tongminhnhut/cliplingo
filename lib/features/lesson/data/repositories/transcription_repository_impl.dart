import 'dart:async';
import 'dart:io';

import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/core/network/dio_error_mapper.dart';
import 'package:cliplingo/features/lesson/data/datasources/audio_extractor.dart';
import 'package:cliplingo/features/lesson/data/datasources/transcription_api.dart';
import 'package:cliplingo/features/lesson/data/models/transcription_response_dto.dart';
import 'package:cliplingo/features/lesson/domain/entities/timed_transcript.dart';
import 'package:cliplingo/features/lesson/domain/repositories/transcription_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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
    AudioExtractor? extractor,
    Future<Directory> Function() tempDirProvider = getTemporaryDirectory,
    Logger? logger,
  }) : _extractor = extractor ?? AudioExtractor(),
       _tempDirProvider = tempDirProvider,
       _fileExists = fileExists ?? _defaultFileExists,
       _fileSize = fileSize ?? _defaultFileSize,
       _logger = logger ?? Logger();

  final TranscriptionApi _api;
  final AudioExtractor _extractor;
  final Future<Directory> Function() _tempDirProvider;
  final bool Function(String path) _fileExists;
  final int Function(String path) _fileSize;
  final Logger _logger;

  static bool _defaultFileExists(String path) => File(path).existsSync();

  static int _defaultFileSize(String path) => File(path).lengthSync();

  @override
  Future<Result<TimedTranscript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
    void Function(TranscriptionProgress progress)? onProgress,
  }) async {
    Directory? workingDirectory;
    try {
      if (!_fileExists(clipPath)) return const Err(ClipNotFoundFailure());
      if (cancellation?.isCancelled ?? false) {
        return const Err(UnknownFailure());
      }

      onProgress?.call(
        const TranscriptionProgress(TranscriptionStage.preparingAudio),
      );
      final timer = Stopwatch()..start();
      AudioExtractionResult extraction = const ExtractionFailed();
      try {
        final tempRoot = await _tempDirProvider();
        final parent = Directory(p.join(tempRoot.path, 'transcription_audio'));
        await parent.create(recursive: true);
        // `Directory.createTemp([prefix])` creates the new directory inside
        // `this`, so the receiver must be the existing parent, not a path
        // that already includes the "job-" prefix (that path does not
        // exist yet and createTemp does not create intermediate dirs).
        workingDirectory = await parent.createTemp('job-');
        if (cancellation?.isCancelled ?? false) {
          return const Err(UnknownFailure());
        }
        extraction = await _extractor.extract(
          clipPath,
          workingDirectory,
          cancellation: cancellation,
        );
      } on Object catch (error, stackTrace) {
        // A temporary directory or the native plugin can be unavailable.
        // Never log the clip path or any extracted content (NFR6) — only
        // the error type/stack trace, so a silent fallback to full-video
        // upload is at least visible in debug logs (see
        // docs/tasks/TASK-006/review.md Round 1, MAJOR finding).
        _logger.w(
          'Audio extraction unavailable: ${error.runtimeType}',
          stackTrace: stackTrace,
        );
      }
      if (cancellation?.isCancelled ?? false) {
        return const Err(UnknownFailure());
      }
      if (extraction is NoAudioTrack) {
        return const Ok(TimedTranscript(segments: []));
      }
      final String path;
      final String filename;
      if (extraction is AudioExtracted) {
        path = extraction.path;
        filename = p.setExtension(p.basename(clipPath), p.extension(path));
      } else {
        if (!kTranscriptionUploadExtensions.containsKey(
          _extensionOf(clipPath),
        )) {
          return const Err(UnsupportedTranscriptionFormatFailure());
        }
        path = clipPath;
        filename = _uploadFileNameFor(clipPath);
      }
      final bytes = _fileSize(path);
      if (bytes > kMaxTranscriptionFileBytes) {
        return const Err(ClipTooLargeFailure());
      }
      if (kDebugMode) {
        _logger.d(
          'originalBytes=${_fileSize(clipPath)} '
          'uploadBytes=$bytes extractionMs=${timer.elapsedMilliseconds}',
        );
      }
      final cancelToken = CancelToken();
      unawaited(cancellation?.whenCancelled.then((_) => cancelToken.cancel()));
      timer.reset();
      int? uploadMs;
      onProgress?.call(
        const TranscriptionProgress(TranscriptionStage.uploading, fraction: 0),
      );
      return await _guard(() async {
        final dto = await _api.transcribe(
          path,
          uploadFileName: filename,
          cancelToken: cancelToken,
          onSendProgress: (sent, total) {
            if (total <= 0 || uploadMs != null || cancelToken.isCancelled) {
              return;
            }
            if (sent >= total) {
              uploadMs = timer.elapsedMilliseconds;
              onProgress?.call(
                const TranscriptionProgress(TranscriptionStage.processing),
              );
            } else {
              onProgress?.call(
                TranscriptionProgress(
                  TranscriptionStage.uploading,
                  fraction: sent / total,
                ),
              );
            }
          },
        );
        if (kDebugMode && uploadMs != null) {
          _logger.d(
            'uploadMs=$uploadMs '
            'serverMs=${timer.elapsedMilliseconds - uploadMs!}',
          );
        }
        return dto.toEntity();
      });
    } on FileSystemException {
      return const Err(ClipNotFoundFailure());
    } on Object catch (error) {
      _logger.e('Transcription failed: ${error.runtimeType}');
      return const Err(UnknownFailure());
    } finally {
      if (workingDirectory != null) {
        try {
          await workingDirectory.delete(recursive: true);
        } on FileSystemException {
          _logger.w('Temporary audio cleanup failed');
        }
      }
    }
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
