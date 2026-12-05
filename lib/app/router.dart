import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/features/home/presentation/pages/home_page.dart';
import 'package:cliplingo/features/lesson/presentation/pages/lesson_page.dart';
import 'package:go_router/go_router.dart';

export 'package:cliplingo/app/app_routes.dart';

/// Builds a fresh router. Tests create their own instance to avoid sharing
/// navigation state.
///
/// Back stack (TASK-005 AC12): Home `push`es Import, Import `push`es
/// Lesson, so back goes Lesson -> Import (same clip) -> Home.
GoRouter createAppRouter({String initialLocation = AppRoutes.home}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.importClip,
        // Only reached from Home's "Choose a clip", which must open the
        // picker directly (FR8).
        builder: (context, state) => const ClipImportPage(autoPick: true),
        routes: [
          GoRoute(
            // Full path: AppRoutes.clipLesson
            path: AppRoutes.clipLessonSegment,
            builder: (context, state) => LessonPage(
              // `extra` is null after a deep link or state restoration;
              // the study screen then shows "clip not found".
              clipPath: switch (state.extra) {
                final ImportedClip clip => clip.path,
                final String path => path,
                _ => null,
              },
            ),
          ),
        ],
      ),
    ],
  );
}

/// The app's router instance.
final GoRouter appRouter = createAppRouter();
