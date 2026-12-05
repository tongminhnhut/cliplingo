import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_word_tile.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Header text for one day section (FR5): "Today", "Yesterday", or a
/// localized date such as "3 December 2026" for anything older.
String formatDayHeader(BuildContext context, DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  final l10n = context.l10n;
  if (diff == 0) return l10n.homeToday;
  if (diff == 1) return l10n.homeYesterday;
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMMMMd(locale).format(target);
}

/// One day's learned words as a `GlassCard`: a header followed by each
/// word as `word (pinyin): meaning` (FR5, AC8).
class HomeDaySection extends StatelessWidget {
  const HomeDaySection({
    required this.day,
    required this.onOpenLesson,
    super.key,
  });

  final LearnedWordsDay day;
  final ValueChanged<int> onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(
        Spacing.s16,
        0,
        Spacing.s16,
        Spacing.s16,
      ),
      padding: const EdgeInsets.all(Spacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatDayHeader(context, day.day),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: Spacing.s8),
          const Divider(height: 1),
          const SizedBox(height: Spacing.s8),
          for (final lesson in day.lessons) ...[
            Semantics(
              button: true,
              label: context.l10n.homeOpenLesson(lesson.title),
              excludeSemantics: true,
              onTap: () => onOpenLesson(lesson.lessonId),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  lesson.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpenLesson(lesson.lessonId),
              ),
            ),
            for (final word in lesson.words)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.s4),
                child: HomeWordTile(word: word),
              ),
            if (lesson != day.lessons.last) const Divider(),
          ],
        ],
      ),
    );
  }
}
