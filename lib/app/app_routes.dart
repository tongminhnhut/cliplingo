/// Route paths. Use these instead of string literals.
///
/// This file must stay a leaf: no imports of pages, features or
/// `router.dart`. Pages import it to navigate, and `router.dart` imports
/// the pages, so keeping the constants here avoids a page <-> router
/// import cycle while keeping a single source of truth.
abstract final class AppRoutes {
  /// Import clip screen (start screen).
  static const importClip = '/';

  /// Study screen (`LessonPage`), opened when a clip is confirmed on the
  /// Import screen. `extra` is the confirmed `ImportedClip`; a plain
  /// `String` path is also accepted. `router.dart` maps it to
  /// `LessonPage.clipPath` (null when `extra` is missing, e.g. after a
  /// deep link or state restoration).
  static const clipLesson = '/clip/lesson';

  /// [clipLesson] relative to its parent route ([importClip]), as
  /// `GoRoute` sub-routes require.
  static const clipLessonSegment = 'clip/lesson';
}
