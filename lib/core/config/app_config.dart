/// Build-time configuration, read from
/// `--dart-define-from-file=config/<env>.json`.
class AppConfig {
  const AppConfig({required this.baseUrl, required this.flavor});

  factory AppConfig.fromEnvironment() => const AppConfig(
    baseUrl: String.fromEnvironment('BASE_URL'),
    flavor: String.fromEnvironment('FLAVOR', defaultValue: 'dev'),
  );

  /// API base URL. Empty until a feature calls an API (TASK-002).
  final String baseUrl;

  /// `dev`, `staging` or `prod`.
  final String flavor;
}
