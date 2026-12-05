import 'package:cliplingo/features/lesson/domain/entities/timed_transcript.dart';
import 'package:json_annotation/json_annotation.dart';

part 'transcription_response_dto.g.dart';

/// Whisper's silence heuristic (TASK-004 spec A8): a segment is dropped
/// when `no_speech_prob > kNoSpeechProbThreshold` **and**
/// `avg_logprob < kMinAvgLogprob`. A missing field means "keep".
const double kNoSpeechProbThreshold = 0.6;

/// See [kNoSpeechProbThreshold].
const double kMinAvgLogprob = -1;

/// Groq `POST /audio/transcriptions` JSON response with
/// `response_format=verbose_json` (OpenAI-compatible). Only `text`,
/// `duration` and `segments` are read; every other field is ignored.
@JsonSerializable(createToJson: false)
class TranscriptionResponseDto {
  const TranscriptionResponseDto({this.text, this.duration, this.segments});

  factory TranscriptionResponseDto.fromJson(Map<String, dynamic> json) =>
      _$TranscriptionResponseDtoFromJson(json);

  final String? text;

  /// Seconds.
  final num? duration;

  final List<TranscriptionSegmentDto>? segments;
}

/// One `segments[]` entry. Times are seconds.
@JsonSerializable(createToJson: false)
class TranscriptionSegmentDto {
  const TranscriptionSegmentDto({
    this.id,
    this.start,
    this.end,
    this.text,
    this.avgLogprob,
    this.noSpeechProb,
  });

  factory TranscriptionSegmentDto.fromJson(Map<String, dynamic> json) =>
      _$TranscriptionSegmentDtoFromJson(json);

  final int? id;
  final num? start;
  final num? end;
  final String? text;

  @JsonKey(name: 'avg_logprob')
  final num? avgLogprob;

  @JsonKey(name: 'no_speech_prob')
  final num? noSpeechProb;
}

/// A segment that survived blank-text and silence filtering, with its
/// clamped start/end still in seconds and its original index kept for a
/// stable sort by [_CleanedSegment.start].
class _CleanedSegment {
  const _CleanedSegment({
    required this.originalIndex,
    required this.start,
    required this.end,
    required this.text,
  });

  final int originalIndex;
  final num start;
  final num end;
  final String text;
}

/// Seconds (as `num`) -> [Duration] with millisecond precision.
Duration _toDuration(num seconds) =>
    Duration(milliseconds: (seconds * 1000).round());

extension TranscriptionResponseDtoMapper on TranscriptionResponseDto {
  /// Applies TASK-004 spec FR12 (plan item #2 for the exact order).
  ///
  /// Throws [FormatException] when `segments` is missing or a segment has a
  /// null `start` (spec AC16).
  TimedTranscript toEntity() {
    final rawSegments = segments;
    if (rawSegments == null) {
      throw const FormatException(
        'Transcription response is missing "segments"',
      );
    }

    final cleaned = <_CleanedSegment>[];
    for (var i = 0; i < rawSegments.length; i++) {
      final segment = rawSegments[i];
      final start = segment.start;
      if (start == null) {
        throw const FormatException(
          'Transcription segment is missing "start"',
        );
      }

      final text = segment.text?.trim() ?? '';
      if (text.isEmpty) continue;

      final noSpeechProb = segment.noSpeechProb;
      final avgLogprob = segment.avgLogprob;
      final isLikelySilence =
          noSpeechProb != null &&
          avgLogprob != null &&
          noSpeechProb > kNoSpeechProbThreshold &&
          avgLogprob < kMinAvgLogprob;
      if (isLikelySilence) continue;

      final clampedStart = start < 0 ? 0 : start;
      final rawEnd = segment.end ?? clampedStart;
      final clampedEnd = rawEnd < clampedStart ? clampedStart : rawEnd;
      cleaned.add(
        _CleanedSegment(
          originalIndex: i,
          start: clampedStart,
          end: clampedEnd,
          text: text,
        ),
      );
    }

    // Stable sort by start: ties keep their original relative order.
    cleaned.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      return byStart != 0
          ? byStart
          : a.originalIndex.compareTo(b.originalIndex);
    });

    final entities = <TranscriptSegment>[
      for (var i = 0; i < cleaned.length; i++)
        TranscriptSegment(
          index: i,
          start: _toDuration(cleaned[i].start),
          end: _toDuration(cleaned[i].end),
          text: cleaned[i].text,
        ),
    ];

    return TimedTranscript(
      segments: entities,
      duration: duration == null ? null : _toDuration(duration!),
    );
  }
}
