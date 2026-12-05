import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:equatable/equatable.dart';

/// One line of the synced script: a transcript segment plus the AI's
/// pinyin and Vietnamese translation (TASK-004 spec FR4, FR11).
///
/// Read-only (editing is a follow-up).
final class LessonLine extends Equatable {
  const LessonLine({
    required this.index,
    required this.start,
    required this.end,
    required this.hanzi,
    this.pinyin = '',
    this.translation = '',
  });

  /// A hanzi-only line (not aligned yet), used while the lesson call runs
  /// or when the AI returned nothing usable for this segment.
  factory LessonLine.fromSegment(TranscriptSegment segment) => LessonLine(
    index: segment.index,
    start: segment.start,
    end: segment.end,
    hanzi: segment.text,
  );

  /// Same as the source [TranscriptSegment.index].
  final int index;

  final Duration start;

  final Duration end;

  /// From the transcription, never rewritten by the LLM. Never blank.
  final String hanzi;

  /// Pinyin with tone marks. `''` = not aligned.
  final String pinyin;

  /// Vietnamese translation. `''` = not aligned.
  final String translation;

  bool get isAligned => pinyin.isNotEmpty || translation.isNotEmpty;

  @override
  List<Object?> get props => [index, start, end, hanzi, pinyin, translation];
}
