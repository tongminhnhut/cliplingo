import 'package:cliplingo/app/router.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class App extends StatelessWidget {
  /// [router] defaults to [appRouter]; tests pass their own.
  const App({this.router, super.key});

  final GoRouter? router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: router ?? appRouter,
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
