import 'package:equatable/equatable.dart';

/// One word the learner met in a lesson, shown on Home as
/// `word (pinyin): meaning` (TASK-005 FR5).
///
/// Home's own entity: it does not import `features/lesson` (feature
/// isolation, ADR-0006). TASK-006 maps stored lesson vocabulary onto it.
final class LearnedWord extends Equatable {
  const LearnedWord({
    required this.word,
    required this.pinyin,
    required this.meaning,
  });

  /// Hanzi.
  final String word;
  final String pinyin;

  /// Vietnamese meaning.
  final String meaning;

  @override
  List<Object?> get props => [word, pinyin, meaning];
}

/// The words learned on one local calendar day (spec A6).
final class LearnedWordsDay extends Equatable {
  const LearnedWordsDay({required this.day, required this.words});

  /// Local date; only year, month and day are meaningful.
  final DateTime day;
  final List<LearnedWord> words;

  @override
  List<Object?> get props => [day, words];
}
