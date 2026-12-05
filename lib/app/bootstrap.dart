import 'package:cliplingo/app/app.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:flutter/widgets.dart';

/// App entry point. Run with
/// `flutter run --dart-define-from-file=config/dev.json`.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies(AppConfig.fromEnvironment());
  runApp(const App());
}
