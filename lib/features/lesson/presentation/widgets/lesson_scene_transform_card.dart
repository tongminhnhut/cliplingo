import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:flutter/material.dart';

/// "Reimagined scene" caption card (TASK-007 FR6, FR7, FR8): a short,
/// clearly-labeled, transformative Vietnamese blurb that recasts the
/// clip's characters/setting as different ones. The caller skips building
/// this widget entirely when [text] is empty (`LessonState.sceneTransform`
/// is `''` whenever there is nothing to show, TASK-007 FR7/AC2/AC4) — this
/// widget never renders an empty/placeholder state itself.
///
/// A `GlassCard` (no blur, NFR2), styled distinctly from the script so it
/// reads as commentary rather than a factual description of the clip. The
/// title follows the UI locale; [text] itself is always Vietnamese
/// (TASK-007 FR8, A2), regardless of app locale.
class LessonSceneTransformCard extends StatelessWidget {
  const LessonSceneTransformCard({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(
        Spacing.s16,
        0,
        Spacing.s16,
        Spacing.s8,
      ),
      padding: const EdgeInsets.all(Spacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.lessonSceneTransformTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: Spacing.s8),
          const Divider(height: 1),
          const SizedBox(height: Spacing.s8),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
