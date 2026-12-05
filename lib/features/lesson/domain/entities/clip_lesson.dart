import 'package:cliplingo/features/lesson/domain/entities/lesson_sentence.dart';
import 'package:cliplingo/features/lesson/domain/entities/vocab_entry.dart';
import 'package:equatable/equatable.dart';

export 'package:cliplingo/features/lesson/domain/entities/lesson_sentence.dart';
export 'package:cliplingo/features/lesson/domain/entities/vocab_entry.dart';

/// Client-side cap on [ClipLesson.vocabulary] (spec A4). The model may
/// ignore the limit in the prompt, so the data layer enforces it.
const int kMaxVocabEntries = 10;

/// The lesson generated for one clip transcript (spec FR3).
final class ClipLesson extends Equatable {
  const ClipLesson({required this.sentences, required this.vocabulary});

  /// In transcript order. Non-empty (the data layer turns "no sentences"
  /// into `LessonGenerationFailure`).
  final List<LessonSentence> sentences;

  /// 0..[kMaxVocabEntries] entries, cleaned and deduplicated by word, in
  /// order of first appearance (spec FR10).
  final List<VocabEntry> vocabulary;

  bool get hasVocabulary => vocabulary.isNotEmpty;

  @override
  List<Object?> get props => [sentences, vocabulary];
}
