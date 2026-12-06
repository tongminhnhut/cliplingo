import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_line.dart';
import 'package:flutter/material.dart';

/// One script line: pinyin (muted) / accent-colored bold hanzi / Vietnamese
/// (TASK-003 card style). Hanzi-only when the line is not aligned
/// (TASK-004 spec FR6, FR11).
///
/// The active line (spec FR4, NFR7) is marked by more than color: a
/// `primaryContainer` tint, a 4 dp leading bar (not a full border, review
/// m5) and the "Current line" semantics label. Inactive hanzi is drawn at
/// reduced opacity (0.8 — 0.6 fails the 3:1 large-text contrast minimum in
/// the light theme, review m1). The accent is `GlassTokens.accent`
/// (TASK-005 FR1, FR17; replaces the former red `lessonAccentColor`), and
/// the tile is a `GlassCard` (no blur, NFR2).
class LessonLineTile extends StatelessWidget {
  const LessonLineTile({required this.line, required this.isActive, super.key});

  final LessonLine line;

  /// The line being spoken (spec FR4).
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.glass.accent;
    final content = Padding(
      padding: const EdgeInsets.all(Spacing.s16),
      child: Column(
        children: [
          if (line.pinyin.isNotEmpty) ...[
            Text(
              line.pinyin,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Spacing.s8),
          ],
          Text(
            line.hanzi,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: isActive ? accent : accent.withValues(alpha: 0.8),
            ),
          ),
          if (line.translation.isNotEmpty) ...[
            const SizedBox(height: Spacing.s8),
            Text(
              line.translation,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ],
      ),
    );

    final card = GlassCard(
      color: isActive ? theme.colorScheme.primaryContainer : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(theme.glass.radius),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isActive)
                Container(
                  width: Spacing.s4,
                  color: theme.colorScheme.primary,
                ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );

    final tile = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.s16,
        vertical: Spacing.s8,
      ),
      child: card,
    );

    return isActive
        ? Semantics(label: context.l10n.lessonCurrentLine, child: tile)
        : tile;
  }
}
