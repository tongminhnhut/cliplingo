import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/entities/timed_transcript.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcription_progress.dart';

export 'package:cliplingo/features/lesson/domain/entities/transcription_progress.dart';

abstract interface class TranscriptionRepository {
  /// Uploads the local clip at [clipPath] and returns its timed transcript
  /// (TASK-004 spec FR2, FR12, FR13).
  ///
  /// Cancelling [cancellation] aborts the in-flight request; the result is
  /// then `Err(UnknownFailure())`.
  ///
  /// - `Ok(transcript)`: cleaned segments (spec FR12), may be empty.
  /// - `Err(...)`: `ClipNotFoundFailure` | `ClipTooLargeFailure`
  ///   | `UnsupportedTranscriptionFormatFailure` | `NetworkFailure`
  ///   | `TimeoutFailure` | `UnauthorizedFailure` | `ForbiddenFailure`
  ///   | `NotFoundFailure` | `ValidationFailure` | `ServerFailure`
  ///   | `UnknownFailure` (incl. cancelled and parse errors).
  ///
  /// Never throws.
  Future<Result<TimedTranscript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
    void Function(TranscriptionProgress progress)? onProgress,
  });
}
