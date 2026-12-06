import 'dart:async';
import 'dart:convert';

import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/core/network/dio_error_mapper.dart';
import 'package:cliplingo/features/lesson/data/datasources/lesson_api.dart';
import 'package:cliplingo/features/lesson/data/models/clip_lesson_dto.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:logger/logger.dart';

/// The AI response was unusable: empty `choices`, truncated (`finish_reason
/// != 'stop'`), null `content`, invalid JSON, wrong shape, or 0 aligned
/// lines after the merge (TASK-004 spec FR11). Private to the data layer;
/// the repository maps it to `LessonGenerationFailure`.
class LessonFormatException implements Exception {
  const LessonFormatException();
}

/// Bridges [CancellationSignal] to Dio, calls [LessonApi] inside a guard,
/// validates the AI response and maps every error to a `Failure`
/// (spec "API contract" status mapping). Never throws.
class LessonRepositoryImpl implements LessonRepository {
  LessonRepositoryImpl(this._api, {Logger? logger})
    : _logger = logger ?? Logger();

  final LessonApi _api;
  final Logger _logger;

  @override
  Future<Result<ClipLesson>> generateLesson(
    List<TranscriptSegment> segments, {
    CancellationSignal? cancellation,
  }) async {
    if (segments.isEmpty) {
      return const Err(LessonGenerationFailure());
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
      final timer = Stopwatch()..start();
      final response = await _api.generate(
        segments,
        cancelToken: cancelToken,
      );
      if (kDebugMode) _logger.d('lessonMs=${timer.elapsedMilliseconds}');
      final choices = response.choices;
      final choice = (choices == null || choices.isEmpty)
          ? null
          : choices.first;
      final finishReason = choice?.finishReason;
      final content = choice?.message?.content;
      if (choice == null || finishReason != 'stop' || content == null) {
        throw const LessonFormatException();
      }

      Object? decoded;
      try {
        decoded = jsonDecode(content);
      } on FormatException {
        throw const LessonFormatException();
      }
      if (decoded is! Map<String, dynamic>) {
        throw const LessonFormatException();
      }

      final lesson = ClipLessonDto.fromJson(decoded).toEntity(segments);
      if (lesson.alignedCount == 0) {
        throw const LessonFormatException();
      }
      return lesson;
    });
  }

  Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on LessonFormatException catch (e) {
      _logger.e('LessonRepository error: ${e.runtimeType}');
      return const Err(LessonGenerationFailure());
    } on DioException catch (e) {
      if (e.response?.statusCode == 400 &&
          _isJsonValidateFailed(e.response?.data)) {
        return const Err(LessonGenerationFailure());
      }
      return Err(mapDioException(e));
    } on Object catch (e, s) {
      // Parse errors (FormatException, TypeError, CheckedFromJsonException)
      // mean the AI output was unusable, same as LessonFormatException
      // above; anything else is unexpected. Never log the transcript,
      // content, body or key.
      _logger.e('LessonRepository error: ${e.runtimeType}', stackTrace: s);
      final isParseError =
          e is FormatException ||
          e is TypeError ||
          e is CheckedFromJsonException;
      return Err(
        isParseError ? const LessonGenerationFailure() : const UnknownFailure(),
      );
    }
  }

  static bool _isJsonValidateFailed(Object? data) {
    if (data is! Map) return false;
    final error = data['error'];
    if (error is! Map) return false;
    return error['code'] == 'json_validate_failed';
  }
}
