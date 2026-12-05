import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/transcription/domain/entities/transcript.dart';

abstract interface class TranscriptionRepository {
  /// Uploads the local clip at [clipPath] and returns its transcript.
  ///
  /// Cancelling [cancellation] aborts the in-flight request; the result is
  /// then `Err(UnknownFailure())`.
  ///
  /// - `Ok(transcript)`: text trimmed, may be empty.
  /// - `Err(...)`: `ClipNotFoundFailure` | `ClipTooLargeFailure`
  ///   | `UnsupportedTranscriptionFormatFailure` | `NetworkFailure`
  ///   | `TimeoutFailure` | `UnauthorizedFailure` | `ForbiddenFailure`
  ///   | `NotFoundFailure` | `ValidationFailure` | `ServerFailure`
  ///   | `UnknownFailure` (incl. cancelled and parse errors).
  ///
  /// Never throws.
  Future<Result<Transcript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
  });
}
