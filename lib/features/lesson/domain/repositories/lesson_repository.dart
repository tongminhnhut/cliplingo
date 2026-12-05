import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';

abstract interface class LessonRepository {
  /// Generates sentences (pinyin + Vietnamese) and vocabulary for a
  /// non-blank Mandarin [transcript] in one AI call.
  ///
  /// Cancelling [cancellation] aborts the in-flight request; the result is
  /// then `Err(UnknownFailure())`.
  ///
  /// - `Ok(lesson)`: at least one sentence; vocabulary cleaned (spec FR10).
  /// - `Err(...)`: `LessonGenerationFailure` | `NetworkFailure`
  ///   | `TimeoutFailure` | `UnauthorizedFailure` | `ForbiddenFailure`
  ///   | `NotFoundFailure` | `ValidationFailure` | `ServerFailure`
  ///   | `UnknownFailure` (incl. cancelled).
  ///
  /// Never throws.
  Future<Result<ClipLesson>> generateLesson(
    String transcript, {
    CancellationSignal? cancellation,
  });
}
