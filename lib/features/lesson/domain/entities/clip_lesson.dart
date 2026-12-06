import 'package:cliplingo/features/lesson/domain/entities/lesson_line.dart';
import 'package:cliplingo/features/lesson/domain/entities/vocab_entry.dart';
import 'package:equatable/equatable.dart';

export 'package:cliplingo/features/lesson/domain/entities/lesson_line.dart';
export 'package:cliplingo/features/lesson/domain/entities/vocab_entry.dart';

/// Client-side cap on [ClipLesson.vocabulary] (TASK-003 spec A4). The model
/// may ignore the limit in the prompt, so the data layer enforces it.
const int kMaxVocabEntries = 10;

/// The lesson generated for one clip's timed transcript (TASK-004 spec
/// FR2, FR11).
final class ClipLesson extends Equatable {
  const ClipLesson({
    required this.lines,
    required this.vocabulary,
    this.sceneTransform = '',
  });

  /// 1:1 with the input segments, same order and times. Lines the AI did
  /// not align are hanzi-only.
  final List<LessonLine> lines;

  /// 0..[kMaxVocabEntries] entries, cleaned and deduplicated by word, in
  /// order of first appearance (TASK-003 spec FR10).
  final List<VocabEntry> vocabulary;

  /// Transformative "reimagined scene" caption (TASK-007 spec FR4). `''`
  /// when absent or blank after cleaning (FR3, FR7).
  final String sceneTransform;

  /// Lines with a non-blank pinyin or translation. `>= 1` on `Ok`.
  int get alignedCount => lines.where((l) => l.isAligned).length;

  bool get hasVocabulary => vocabulary.isNotEmpty;

  bool get hasSceneTransform => sceneTransform.isNotEmpty;

  @override
  List<Object?> get props => [lines, vocabulary, sceneTransform];
}
