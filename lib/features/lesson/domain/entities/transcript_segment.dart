import 'package:equatable/equatable.dart';

/// One timed segment of a clip's transcript, already cleaned by the data
/// layer (TASK-004 spec FR12).
final class TranscriptSegment extends Equatable {
  const TranscriptSegment({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
  });

  /// `0..n-1` after cleaning. Also the `id` sent to the lesson LLM.
  final int index;

  /// `>= 0`, non-decreasing across the list.
  final Duration start;

  /// `>= start`.
  final Duration end;

  /// Trimmed hanzi as transcribed. Never blank.
  final String text;

  @override
  List<Object?> get props => [index, start, end, text];
}
