import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:equatable/equatable.dart';

export 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';

/// The timed transcript of one clip (TASK-004 spec FR2).
final class TimedTranscript extends Equatable {
  const TimedTranscript({required this.segments, this.duration});

  /// Cleaned segments (spec FR12), sorted by start. May be empty (silent
  /// clip, spec FR8).
  final List<TranscriptSegment> segments;

  /// Audio duration reported by the provider, if any.
  final Duration? duration;

  bool get hasSpeech => segments.isNotEmpty;

  @override
  List<Object?> get props => [segments, duration];
}
