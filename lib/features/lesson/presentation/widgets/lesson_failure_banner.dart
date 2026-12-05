import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Inline lesson-error card above the hanzi-only script: [message] and a
/// "Try again" `TextButton` (TASK-004 spec FR10, plan item #6).
class LessonFailureBanner extends StatelessWidget {
  const LessonFailureBanner({
    required this.message,
    required this.onRetry,
    super.key,
  });

  /// Already localized (`failure.toMessage(context.l10n)`).
  final String message;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onRetry = this.onRetry;
    return Card(
      margin: const EdgeInsets.fromLTRB(
        Spacing.s16,
        Spacing.s8,
        Spacing.s16,
        0,
      ),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s16),
        child: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(width: Spacing.s12),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: Spacing.s8),
              TextButton(
                onPressed: onRetry,
                child: Text(context.l10n.actionTryAgain),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
