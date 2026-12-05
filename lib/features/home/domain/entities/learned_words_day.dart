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

final class StudiedLesson extends Equatable {
  const StudiedLesson({
    required this.lessonId,
    required this.title,
    required this.savedAt,
    required this.words,
  });

  final int lessonId;
  final String title;
  final DateTime savedAt;
  final List<LearnedWord> words;

  @override
  List<Object?> get props => [lessonId, title, savedAt, words];
}

/// Lessons grouped by local calendar day and ordered newest first.
final class LearnedWordsDay extends Equatable {
  const LearnedWordsDay({required this.day, required this.lessons});

  final DateTime day;
  final List<StudiedLesson> lessons;

  @override
  List<Object?> get props => [day, lessons];
}
