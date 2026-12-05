import 'dart:async';

import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/app/router.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/core/widgets/coming_soon_page.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  setUp(
    () => configureDependencies(const AppConfig(baseUrl: '', flavor: 'test')),
  );

  tearDown(getIt.reset);

  Future<void> pumpRouter(WidgetTester tester, GoRouter router) =>
      tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );

  testWidgets('"/" renders ClipImportPage', (tester) async {
    final router = createAppRouter();
    await pumpRouter(tester, router);

    expect(find.byType(ClipImportPage), findsOneWidget);
    expect(find.byType(ComingSoonPage), findsNothing);
  });

  testWidgets('"/clip/next" renders ComingSoonPage with the extra clip', (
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

    unawaited(router.push('/clip/next', extra: clip));
    await tester.pump();
    await tester.pump();

    expect(find.byType(ComingSoonPage), findsOneWidget);
    expect(find.byKey(const Key('coming_soon_clip_name')), findsOneWidget);
    expect(find.text('a.mp4'), findsOneWidget);
  });

  testWidgets(
    '"/clip/next" renders ComingSoonPage with a null clip when there is no '
    'extra (e.g. deep link / state restoration)',
    (tester) async {
      final router = createAppRouter(initialLocation: '/clip/next');
      await pumpRouter(tester, router);

      expect(find.byType(ComingSoonPage), findsOneWidget);
      expect(find.byKey(const Key('coming_soon_clip_name')), findsNothing);
    },
  );
}
