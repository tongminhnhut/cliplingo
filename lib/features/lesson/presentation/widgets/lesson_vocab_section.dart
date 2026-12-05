import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/lesson/domain/entities/vocab_entry.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_colors.dart';
import 'package:flutter/material.dart';

/// "New words" card: `word (pinyin): meaning` per entry, or "No new words
/// in this clip" when [entries] is empty (spec FR6, FR7, plan item #4).
class LessonVocabSection extends StatelessWidget {
  const LessonVocabSection({required this.entries, super.key});

  final List<VocabEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Card(
      margin: const EdgeInsets.fromLTRB(
        Spacing.s16,
        Spacing.s8,
        Spacing.s16,
        Spacing.s24,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.lessonNewWordsTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: Spacing.s8),
            const Divider(height: 1),
            const SizedBox(height: Spacing.s8),
            if (entries.isEmpty)
              Text(l10n.lessonNoNewWords, style: theme.textTheme.bodyMedium)
            else
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.s4),
                  child: _VocabLine(
                    entry: entry,
                    accent: lessonAccentColor(theme.brightness),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _VocabLine extends StatelessWidget {
  const _VocabLine({required this.entry, required this.accent});

  final VocabEntry entry;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style.merge(
      Theme.of(context).textTheme.bodyMedium,
    );
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(
            text: entry.word,
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
          if (entry.pinyin.isNotEmpty)
            TextSpan(
              text: ' (${entry.pinyin})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          TextSpan(text: ': ${entry.meaning}'),
        ],
      ),
    );
  }
}
