import 'package:equatable/equatable.dart';

/// Every error the UI can show. Add a subclass here and a case in
/// `failure_message.dart`; the exhaustive switch there will not compile
/// until the new failure has a localized message.
sealed class Failure extends Equatable {
  const Failure();

  @override
  List<Object?> get props => [];
}

// ---- Network (used once a feature calls an API) ----

final class NetworkFailure extends Failure {
  const NetworkFailure();
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure();
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure();
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure();
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure();
}

final class ValidationFailure extends Failure {
  const ValidationFailure(this.fieldErrors);

  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => [fieldErrors];
}

final class ServerFailure extends Failure {
  const ServerFailure({this.statusCode, this.code});

  final int? statusCode;
  final String? code;

  @override
  List<Object?> get props => [statusCode, code];
}

// ---- Local media / files ----

/// The platform denied (or restricted) access to media or files.
final class MediaPermissionDeniedFailure extends Failure {
  const MediaPermissionDeniedFailure();
}

/// The picked file is not one of the supported video formats.
final class UnsupportedClipFailure extends Failure {
  const UnsupportedClipFailure();
}

/// The picked file has no local path or is empty (0 bytes).
final class UnreadableClipFailure extends Failure {
  const UnreadableClipFailure();
}

/// The video player could not initialize the clip (corrupt file or codec).
final class UnplayableClipFailure extends Failure {
  const UnplayableClipFailure();
}

/// The clip is over the size limit (checked in the repository) or the
/// duration limit (checked in the cubit once the player reports it).
final class ClipExceedsLimitFailure extends Failure {
  const ClipExceedsLimitFailure();
}

// ---- Transcription ----

/// No clip path given, or the file no longer exists.
final class ClipNotFoundFailure extends Failure {
  const ClipNotFoundFailure();
}

/// Over the transcription provider's upload limit (client check or HTTP 413).
final class ClipTooLargeFailure extends Failure {
  const ClipTooLargeFailure();
}

/// The provider cannot transcribe this file type (client check, HTTP 415,
/// or HTTP 400 about the file format).
final class UnsupportedTranscriptionFormatFailure extends Failure {
  const UnsupportedTranscriptionFormatFailure();
}

// ---- Lesson ----

/// The AI response was unusable: truncated, not JSON, wrong shape, no
/// aligned segment, or Groq 400 `json_validate_failed`.
final class LessonGenerationFailure extends Failure {
  const LessonGenerationFailure();
}

// ---- Fallback ----

final class UnknownFailure extends Failure {
  const UnknownFailure();
}

final class SavedLessonNotFoundFailure extends Failure {
  const SavedLessonNotFoundFailure();
}

final class LocalStorageFailure extends Failure {
  const LocalStorageFailure();
}
