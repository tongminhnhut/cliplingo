import 'dart:convert';

import 'package:cliplingo/features/lesson/data/datasources/lesson_prompt.dart';
import 'package:cliplingo/features/lesson/data/models/chat_completion_response_dto.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:dio/dio.dart';

/// Path appended to `AppConfig.transcriptionBaseUrl` (the Groq base URL).
const String kChatCompletionsPath = '/chat/completions';

/// Per-request send timeout (spec A7).
const Duration kLessonSendTimeout = Duration(seconds: 30);

/// Per-request receive timeout (spec A7). Longer than the global default.
const Duration kLessonReceiveTimeout = Duration(seconds: 90);

/// `max_completion_tokens` (spec A7).
const int kLessonMaxCompletionTokens = 8192;

/// `temperature` (spec A7).
const double kLessonTemperature = 0.2;

/// Groq Chat Completions client (OpenAI-compatible wire contract). The only
/// class that knows the lesson wire contract (spec "API contract").
///
/// The `Authorization` header is attached to this request only, never to
/// the shared [Dio] options (ADR-0003, ADR-0004).
class LessonApi {
  LessonApi(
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

  /// POSTs the JSON chat completion to `$baseUrl$kChatCompletionsPath`.
  /// The user message is `{"segments":[{"id":<index>,"text":<hanzi>}]}`
  /// built from [segments] (TASK-004 spec "API contract" §2).
  ///
  /// May throw [DioException] or [FormatException] (non-map body).
  Future<ChatCompletionResponseDto> generate(
    List<TranscriptSegment> segments, {
    CancelToken? cancelToken,
  }) async {
    final userContent = _userContentFor(segments);
    final response = await _dio.post<Object?>(
      '$_baseUrl$kChatCompletionsPath',
      data: {
        'model': _model,
        'messages': [
          {'role': 'system', 'content': kLessonSystemPrompt},
          // Segment texts are untrusted content; they go in the user
          // message only, never merged into the system prompt (NFR4).
          {'role': 'user', 'content': userContent},
        ],
        'response_format': {
          'type': 'json_schema',
          'json_schema': {
            'name': 'clip_lesson',
            'strict': true,
            'schema': kLessonJsonSchema,
          },
        },
        'temperature': kLessonTemperature,
        'max_completion_tokens': kLessonMaxCompletionTokens,
        'reasoning_effort': 'low',
      },
      cancelToken: cancelToken,
      options: Options(
        headers: {'Authorization': 'Bearer $_apiKey'},
        sendTimeout: kLessonSendTimeout,
        receiveTimeout: kLessonReceiveTimeout,
      ),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Lesson response body is not a JSON object');
    }
    return ChatCompletionResponseDto.fromJson(data);
  }

  /// `jsonEncode({'segments': [{'id': s.index, 'text': s.text}, ...]})`.
  static String _userContentFor(List<TranscriptSegment> segments) =>
      jsonEncode({
        'segments': [
          for (final segment in segments)
            {'id': segment.index, 'text': segment.text},
        ],
      });
}
