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
}
