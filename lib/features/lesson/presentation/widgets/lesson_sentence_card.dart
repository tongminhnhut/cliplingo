import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_sentence.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_colors.dart';
import 'package:flutter/material.dart';

/// Centered pinyin / red bold hanzi / Vietnamese card (spec FR5,
/// plan item #4).
class LessonSentenceCard extends StatelessWidget {
  const LessonSentenceCard({required this.sentence, super.key});

  final LessonSentence sentence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = lessonAccentColor(theme.brightness);
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: Spacing.s16,
        vertical: Spacing.s8,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s16),
        child: Column(
          children: [
            if (sentence.pinyin.isNotEmpty)
              Text(
                sentence.pinyin,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: Spacing.s8),
            Text(
              sentence.hanzi,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
            if (sentence.translation.isNotEmpty) ...[
              const SizedBox(height: Spacing.s8),
              Text(
                sentence.translation,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
