import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/core/widgets/coming_soon_page.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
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
            // Full path: AppRoutes.clipNext
            path: AppRoutes.clipNextSegment,
            builder: (context, state) {
              final extra = state.extra;
              return ComingSoonPage(
                clip: extra is ImportedClip ? extra : null,
              );
            },
          ),
        ],
      ),
    ],
  );
}

/// The app's router instance.
final GoRouter appRouter = createAppRouter();
