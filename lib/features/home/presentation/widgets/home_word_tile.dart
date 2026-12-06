import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:flutter/material.dart';

/// One learned word as `word (pinyin): meaning` (FR5, AC8), matching the
/// Lesson "New words" rich-text pattern (`LessonVocabSection._VocabLine`).
///
/// The word is shown in `GlassTokens.accent` (TASK-005 FR1: replaces the
/// red hanzi accent).
class HomeWordTile extends StatelessWidget {
  const HomeWordTile({required this.word, super.key});

  final LearnedWord word;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.glass.accent;
    final baseStyle = DefaultTextStyle.of(context).style.merge(
      theme.textTheme.bodyMedium,
    );
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(
            text: word.word,
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
          if (word.pinyin.isNotEmpty)
            TextSpan(
              text: ' (${word.pinyin})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          TextSpan(text: ': ${word.meaning}'),
        ],
      ),
    );
  }
}
