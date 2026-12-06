import 'package:cliplingo/app/app.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/app/router.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/features/home/presentation/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mocks.dart';

void main() {
  // Smoke test: the app boots end-to-end (DI + router + theme + l10n) and
  // lands on the Home screen (TASK-005 FR4, AC6), using the same
  // `configureDependencies` the real `bootstrap()` calls -- a test override
  // of `AppConfig` only, no network/file-system/clock faking needed since
  // this task has no API calls (NFR8).
  setUp(() async {
    await configureDependencies(const AppConfig(baseUrl: '', flavor: 'test'));
    await useEmptyHistory();
  });

  tearDown(getIt.reset);

  testWidgets('boots to the Home screen with the choose-clip button', (
    tester,
  ) async {
    await tester.pumpWidget(App(router: createAppRouter()));
    await tester.pump();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byKey(HomeView.chooseClipButtonKey), findsOneWidget);
  });

  testWidgets('uses the app title for the window/task title', (tester) async {
    await tester.pumpWidget(App(router: createAppRouter()));
    await tester.pump();

    final materialApp = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    // onGenerateTitle is wired through MaterialApp.router; just assert it is
    // set (actual text is covered by failure_message/l10n generation).
    expect(materialApp.onGenerateTitle, isNotNull);
  });
}
