import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/features/lesson/presentation/pages/lesson_page.dart';
import 'package:cliplingo/features/transcription/presentation/pages/transcript_page.dart';
import 'package:go_router/go_router.dart';

export 'package:cliplingo/app/app_routes.dart';

/// Builds a fresh router. Tests create their own instance to avoid sharing
/// navigation state.
GoRouter createAppRouter({String initialLocation = AppRoutes.importClip}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.importClip,
        builder: (context, state) => const ClipImportPage(),
        routes: [
          GoRoute(
            // Full path: AppRoutes.clipTranscript
            path: AppRoutes.clipTranscriptSegment,
            builder: (context, state) => TranscriptPage(
              // `extra` is null after a deep link or state restoration;
              // the transcript screen then shows "clip not found".
              clipPath: switch (state.extra) {
                final ImportedClip clip => clip.path,
                final String path => path,
                _ => null,
              },
            ),
          ),
          GoRoute(
            // Full path: AppRoutes.clipLesson
            path: AppRoutes.clipLessonSegment,
            builder: (context, state) => switch (state.extra) {
              final ClipLessonArgs args => LessonPage(
                clipPath: args.clipPath,
                transcript: args.transcript,
              ),
              // `extra` is null after a deep link or state restoration;
              // the lesson screen then shows "no transcript to study".
              _ => const LessonPage(clipPath: null, transcript: null),
            },
          ),
        ],
      ),
    ],
  );
}

/// The app's router instance.
final GoRouter appRouter = createAppRouter();
