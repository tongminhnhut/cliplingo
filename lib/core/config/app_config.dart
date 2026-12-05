/// Build-time configuration, read from
/// `--dart-define-from-file=config/<env>.json`.
class AppConfig {
  const AppConfig({
    required this.baseUrl,
    required this.flavor,
    this.transcriptionBaseUrl = defaultTranscriptionBaseUrl,
    this.transcriptionApiKey = '',
    this.transcriptionModel = defaultTranscriptionModel,
  });

  // The analyzer const-evaluates `String.fromEnvironment` to its default
  // and flags it as redundant; the values are only known at build time.
  // ignore_for_file: avoid_redundant_argument_values
  factory AppConfig.fromEnvironment() => const AppConfig(
    baseUrl: String.fromEnvironment('BASE_URL'),
    flavor: String.fromEnvironment('FLAVOR', defaultValue: 'dev'),
    transcriptionBaseUrl: String.fromEnvironment(
      'GROQ_BASE_URL',
      defaultValue: defaultTranscriptionBaseUrl,
    ),
    transcriptionApiKey: String.fromEnvironment('GROQ_API_KEY'),
    transcriptionModel: String.fromEnvironment(
      'TRANSCRIPTION_MODEL',
      defaultValue: defaultTranscriptionModel,
    ),
  );

  static const String defaultTranscriptionBaseUrl =
      'https://api.groq.com/openai/v1';
  static const String defaultTranscriptionModel = 'whisper-large-v3-turbo';

  /// Backend API base URL. Unused until the app has its own backend.
  final String baseUrl;

  /// `dev`, `staging` or `prod`.
  final String flavor;

  /// Groq API base URL (`GROQ_BASE_URL`), without a trailing slash. Groq
  /// exposes an OpenAI-compatible `/audio/transcriptions` endpoint.
  final String transcriptionBaseUrl;

  /// Groq API key (`GROQ_API_KEY`). Dev-only: a key compiled into the
  /// app can be extracted, so a backend proxy is required before any public
  /// release (ADR-0003). Never log this value.
  final String transcriptionApiKey;

  /// Transcription model id (`TRANSCRIPTION_MODEL`).
  final String transcriptionModel;
}
