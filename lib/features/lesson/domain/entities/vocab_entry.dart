import 'package:equatable/equatable.dart';

/// One "New words" entry, rendered as `word (pinyin): meaning`.
final class VocabEntry extends Equatable {
  const VocabEntry({
    required this.word,
    required this.pinyin,
    required this.meaning,
  });

  /// The word or idiom as it appears in the transcript. Never blank.
  final String word;

  /// Pinyin with tone marks. May be empty; the UI then omits ` (pinyin)`.
  final String pinyin;

  /// Concise Vietnamese meaning. Never blank.
  final String meaning;

  @override
  List<Object?> get props => [word, pinyin, meaning];
}
