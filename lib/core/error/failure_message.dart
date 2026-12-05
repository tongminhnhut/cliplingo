import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/l10n/gen/app_localizations.dart';

/// Converts a [Failure] to user-facing text. The UI never shows raw
/// exception or server messages.
extension FailureMessage on Failure {
  String toMessage(AppLocalizations l10n) => switch (this) {
    NetworkFailure() => l10n.errorNoConnection,
    TimeoutFailure() => l10n.errorTimeout,
    UnauthorizedFailure() => l10n.errorSessionExpired,
    ForbiddenFailure() => l10n.errorForbidden,
    NotFoundFailure() => l10n.errorNotFound,
    ValidationFailure() => l10n.errorInvalidInput,
    MediaPermissionDeniedFailure() => l10n.errorMediaPermissionDenied,
    UnsupportedClipFailure() => l10n.errorUnsupportedClip,
    UnreadableClipFailure() => l10n.errorUnreadableClip,
    UnplayableClipFailure() => l10n.errorUnplayableClip,
    ClipExceedsLimitFailure() => l10n.errorClipExceedsLimit,
    ClipNotFoundFailure() => l10n.errorClipNotFound,
    ClipTooLargeFailure() => l10n.errorClipTooLargeToTranscribe,
    UnsupportedTranscriptionFormatFailure() =>
      l10n.errorTranscriptionUnsupportedFormat,
    SavedLessonNotFoundFailure() => l10n.errorSavedLessonNotFound,
    LocalStorageFailure() => l10n.errorLocalStorage,
    LessonGenerationFailure() => l10n.errorLessonGeneration,
    ServerFailure() || UnknownFailure() => l10n.errorGeneric,
  };
}
