import 'package:cliplingo/features/transcription/domain/entities/transcript.dart';
import 'package:json_annotation/json_annotation.dart';

part 'transcription_response_dto.g.dart';

/// Groq `POST /audio/transcriptions` JSON response (OpenAI-compatible).
/// Only `text` is read;
/// `usage` and any other fields are ignored.
@JsonSerializable(createToJson: false)
class TranscriptionResponseDto {
  const TranscriptionResponseDto({this.text});

  factory TranscriptionResponseDto.fromJson(Map<String, dynamic> json) =>
      _$TranscriptionResponseDtoFromJson(json);

  final String? text;
}

extension TranscriptionResponseDtoMapper on TranscriptionResponseDto {
  /// Throws [FormatException] when `text` is missing.
  /// Returns `Transcript(text: text.trim())`.
  Transcript toEntity() {
    final value = text;
    if (value == null) {
      throw const FormatException('Transcription response is missing "text"');
    }
    return Transcript(text: value.trim());
  }
}
