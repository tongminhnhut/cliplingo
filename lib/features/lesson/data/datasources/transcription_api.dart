import 'package:cliplingo/features/lesson/data/models/transcription_response_dto.dart';
import 'package:dio/dio.dart';

/// Per-request upload timeout (spec A6). Longer than the global default.
const Duration kTranscriptionSendTimeout = Duration(seconds: 120);

/// Per-request response timeout (spec A6). Longer than the global default.
const Duration kTranscriptionReceiveTimeout = Duration(seconds: 180);

/// Source language sent with every request (spec A12).
const String kTranscriptionLanguage = 'zh';

/// Path appended to `AppConfig.transcriptionBaseUrl`.
const String kTranscriptionPath = '/audio/transcriptions';

/// Groq Audio Transcriptions client (OpenAI-compatible wire contract). The
/// only class that knows the wire contract (spec "API contract").
///
/// The `Authorization` header is attached to this request only, never to
/// the shared [Dio] options (ADR-0003).
class TranscriptionApi {
  TranscriptionApi(
    this._dio, {
    required String baseUrl,
    required String apiKey,
    required String model,
  }) : _baseUrl = baseUrl,
       _apiKey = apiKey,
       _model = model;

  final Dio _dio;
  final String _baseUrl;
  final String _apiKey;
  final String _model;

  /// POSTs multipart `{file, model, language, response_format}` to
  /// `$baseUrl$kTranscriptionPath`, streaming the file from disk.
  /// [uploadFileName] is the multipart filename (TASK-004 spec FR13: the
  /// original basename, or `<basename>.mp4` for mov/m4v); the bytes are
  /// never modified.
  ///
  /// May throw [DioException] or [FormatException] (non-map body).
  Future<TranscriptionResponseDto> transcribe(
    String filePath, {
    required String uploadFileName,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: uploadFileName),
      'model': _model,
      'language': kTranscriptionLanguage,
      'response_format': 'verbose_json',
    });
    final response = await _dio.post<Object?>(
      '$_baseUrl$kTranscriptionPath',
      data: formData,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      options: Options(
        headers: {'Authorization': 'Bearer $_apiKey'},
        sendTimeout: kTranscriptionSendTimeout,
        receiveTimeout: kTranscriptionReceiveTimeout,
      ),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException(
        'Transcription response body is not a JSON object',
      );
    }
    return TranscriptionResponseDto.fromJson(data);
  }
}
