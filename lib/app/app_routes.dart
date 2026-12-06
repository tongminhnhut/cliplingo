/// Route paths. Use these instead of string literals.
///
/// This file must stay a leaf: no imports of pages, features or
/// `router.dart`. Pages import it to navigate, and `router.dart` imports
/// the pages, so keeping the constants here avoids a page <-> router
/// import cycle while keeping a single source of truth.
abstract final class AppRoutes {
  /// Home screen (start screen, TASK-005 FR4): learned words by day and a
  /// pinned "Choose a clip" button.
  static const home = '/';

  /// Opens a previously saved lesson from Home.
  static const savedLesson = '/lesson/:id';
  static String savedLessonPath(int id) => '/lesson/$id';

  /// Import clip screen. Pushed from [home]; it opens the system picker on
  /// arrival (`ClipImportPage(autoPick: true)`, TASK-005 FR8).
  static const importClip = '/clip';

  /// Opens a lesson from an imported clip or a local file path.
  static const clipLesson = '/clip/lesson';

  /// [clipLesson] relative to its parent route ([importClip]), as
  /// `GoRoute` sub-routes require.
  static const clipLessonSegment = 'lesson';
}
