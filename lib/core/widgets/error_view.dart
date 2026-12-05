import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/state_icon_badge.dart';
import 'package:flutter/material.dart';

/// Full-area error with an optional retry action.
///
/// [message] must already be localized (use `failure.toMessage(l10n)`).
/// [retryLabel] defaults to `l10n.actionTryAgain`.
class ErrorView extends StatelessWidget {
  const ErrorView({
    required this.message,
    this.onRetry,
    this.retryLabel,
    super.key,
  });

  static const retryButtonKey = Key('error_view_retry');

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onRetry = this.onRetry;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StateIconBadge(
              icon: Icons.error_outline,
              background: theme.colorScheme.errorContainer,
              foreground: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(height: Spacing.s16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: Spacing.s24),
              FilledButton(
                key: retryButtonKey,
                onPressed: onRetry,
                child: Text(retryLabel ?? context.l10n.actionTryAgain),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
