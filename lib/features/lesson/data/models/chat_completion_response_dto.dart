import 'package:json_annotation/json_annotation.dart';

part 'chat_completion_response_dto.g.dart';

/// Groq `POST /chat/completions` JSON response (OpenAI-compatible). Only
/// `choices[0].message.content` and `choices[0].finish_reason` are read;
/// `usage` and any other fields are ignored.
@JsonSerializable(createToJson: false)
class ChatCompletionResponseDto {
  const ChatCompletionResponseDto({this.choices});

  factory ChatCompletionResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ChatCompletionResponseDtoFromJson(json);

  final List<ChatChoiceDto>? choices;
}

@JsonSerializable(createToJson: false)
class ChatChoiceDto {
  const ChatChoiceDto({this.message, this.finishReason});

  factory ChatChoiceDto.fromJson(Map<String, dynamic> json) =>
      _$ChatChoiceDtoFromJson(json);

  final ChatMessageDto? message;

  /// `stop` when complete; anything else (e.g. `length`) means the JSON
  /// may be truncated.
  @JsonKey(name: 'finish_reason')
  final String? finishReason;
}

@JsonSerializable(createToJson: false)
class ChatMessageDto {
  const ChatMessageDto({this.content});

  factory ChatMessageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageDtoFromJson(json);

  /// The lesson JSON as a string (parsed into `ClipLessonDto`).
  final String? content;
}
