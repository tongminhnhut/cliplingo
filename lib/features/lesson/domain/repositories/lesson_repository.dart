import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';

abstract interface class LessonRepository {
  /// Generates pinyin + Vietnamese per segment and the "New words" list in
  /// one AI call, then merges the output into [segments] by id (TASK-004
  /// spec FR2, FR11).
  ///
  /// Cancelling [cancellation] aborts the in-flight request; the result is
  /// then `Err(UnknownFailure())`.
  ///
  /// - `Ok(lesson)`: `lines.length == segments.length` (same order and
  ///   times), `alignedCount >= 1`; vocabulary cleaned.
  /// - `Err(...)`: `LessonGenerationFailure` (incl. zero alignment and an
  ///   empty [segments] input, which makes no call) | `NetworkFailure`
  ///   | `TimeoutFailure` | `UnauthorizedFailure` | `ForbiddenFailure`
  ///   | `NotFoundFailure` | `ValidationFailure` | `ServerFailure`
  ///   | `UnknownFailure` (incl. cancelled).
  ///
  /// Never throws.
  Future<Result<ClipLesson>> generateLesson(
    List<TranscriptSegment> segments, {
    CancellationSignal? cancellation,
  });
}
