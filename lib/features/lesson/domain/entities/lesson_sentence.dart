import 'package:equatable/equatable.dart';

/// One sentence of the transcript with its pinyin and Vietnamese
/// translation. Read-only (editing is a follow-up, spec Q3).
final class LessonSentence extends Equatable {
  const LessonSentence({
    required this.hanzi,
    required this.pinyin,
    required this.translation,
  });

  /// Chinese characters as transcribed. Never blank (data layer guarantees).
  final String hanzi;

  /// Pinyin with tone marks. May be empty if the model omitted it.
  final String pinyin;

  /// Vietnamese translation. May be empty.
  final String translation;

  @override
  List<Object?> get props => [hanzi, pinyin, translation];
}
