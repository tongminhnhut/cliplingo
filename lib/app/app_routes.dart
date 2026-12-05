/// Route paths. Use these instead of string literals.
///
/// This file must stay a leaf: no imports of pages, features or
/// `router.dart`. Pages import it to navigate, and `router.dart` imports
/// the pages, so keeping the constants here avoids a page <-> router
/// import cycle while keeping a single source of truth.
abstract final class AppRoutes {
  /// Import clip screen (start screen).
  static const importClip = '/';

  /// Transcript screen, shown after a clip is confirmed. `extra` is the
  /// confirmed `ImportedClip` (a plain `String` path is also accepted).
  static const clipTranscript = '/clip/transcript';

  /// [clipTranscript] relative to its parent route ([importClip]), as
  /// `GoRoute` sub-routes require.
  static const clipTranscriptSegment = 'clip/transcript';

  /// Lesson screen, opened from the Transcript screen. `extra` is a
  /// [ClipLessonArgs] record.
  static const clipLesson = '/clip/lesson';

  /// [clipLesson] relative to its parent route ([importClip]).
  static const clipLessonSegment = 'clip/lesson';
}

/// Route `extra` for [AppRoutes.clipLesson]. A plain record, so neither
/// `features/transcription` (the caller) nor `features/lesson` (the
/// target) has to import the other (ADR-0004).
typedef ClipLessonArgs = ({String? clipPath, String transcript});
