import 'package:cliplingo/app/app.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// App entry point. Run with
/// `flutter run --dart-define-from-file=config/dev.json`.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final notices = await rootBundle.loadString(
      'assets/licenses/ffmpeg-audio.txt',
    );
    yield LicenseEntryWithLineBreaks(
      const ['FFmpeg and bundled audio libraries'],
      notices,
    );
  });
  await configureDependencies(AppConfig.fromEnvironment());
  runApp(const App());
}
