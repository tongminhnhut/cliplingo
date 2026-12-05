import 'package:cliplingo/app/app.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/app/router.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Smoke test: the app boots end-to-end (DI + router + theme + l10n) and
  // lands on the Import clip screen (FR1, AC1), using the same
  // `configureDependencies` the real `bootstrap()` calls -- a test override
  // of `AppConfig` only, no network/file-system/clock faking needed since
  // this task has no API calls (NFR8).
  setUp(
    () => configureDependencies(const AppConfig(baseUrl: '', flavor: 'test')),
  );

  tearDown(getIt.reset);

  testWidgets('boots to the Import clip screen showing the empty state', (
    tester,
  ) async {
    await tester.pumpWidget(App(router: createAppRouter()));
    await tester.pump();

    expect(find.byType(ClipImportPage), findsOneWidget);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.byKey(EmptyView.actionButtonKey), findsOneWidget);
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
