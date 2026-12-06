import 'dart:async';

import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/app/router.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_source.dart';
import 'package:cliplingo/features/lesson/presentation/pages/lesson_page.dart';
import 'package:cliplingo/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/mocks.dart';

void main() {
  setUp(() async {
    await configureDependencies(const AppConfig(baseUrl: '', flavor: 'test'));
    await useEmptyHistory();
  });

  tearDown(getIt.reset);

  Future<void> pumpRouter(WidgetTester tester, GoRouter router) =>
      tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );

  testWidgets('"/clip" renders ClipImportPage', (tester) async {
    final router = createAppRouter(initialLocation: AppRoutes.importClip);
    await pumpRouter(tester, router);

    expect(find.byType(ClipImportPage), findsOneWidget);
    expect(find.byType(LessonPage), findsNothing);
  });

  testWidgets('"/clip/lesson" renders LessonPage with the extra clip', (
    tester,
  ) async {
    const clip = ImportedClip(
      path: '/cache/a.mp4',
      name: 'a.mp4',
      sizeBytes: 1024,
      extension: 'mp4',
    );
    final router = createAppRouter();
    await pumpRouter(tester, router);

    unawaited(router.push(AppRoutes.clipLesson, extra: clip));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LessonPage), findsOneWidget);
    expect(
      (tester.widget<LessonPage>(find.byType(LessonPage)).source
              as ImportedClipSource)
          .clipPath,
      clip.path,
    );
  });

  testWidgets('"/clip/lesson" renders LessonPage with a String path extra', (
    tester,
  ) async {
    final router = createAppRouter();
    await pumpRouter(tester, router);

    unawaited(router.push(AppRoutes.clipLesson, extra: '/cache/b.mov'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LessonPage), findsOneWidget);
    expect(
      (tester.widget<LessonPage>(find.byType(LessonPage)).source
              as ImportedClipSource)
          .clipPath,
      '/cache/b.mov',
    );
  });

  testWidgets(
    '"/clip/lesson" renders LessonPage with a null clip path when '
    'there is no '
    'extra (e.g. deep link / state restoration)',
    (tester) async {
      final router = createAppRouter(
        initialLocation: AppRoutes.clipLesson,
      );
      await pumpRouter(tester, router);

      expect(find.byType(LessonPage), findsOneWidget);
      expect(
        (tester.widget<LessonPage>(find.byType(LessonPage)).source
                as ImportedClipSource)
            .clipPath,
        isNull,
      );
    },
  );
}
