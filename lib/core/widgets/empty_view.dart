import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/state_icon_badge.dart';
import 'package:flutter/material.dart';

/// Full-area empty state with an optional primary action.
/// All texts must already be localized.
class EmptyView extends StatelessWidget {
  const EmptyView({
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  static const actionButtonKey = Key('empty_view_action');

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actionLabel = this.actionLabel;
    final onAction = this.onAction;
    // Scrolls within the available space instead of a plain `Center`, so a
    // tall caption at text scale 2.0 (or a short/landscape viewport) never
    // overflows — it scrolls instead of throwing (review.md round 1, M2).
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight - Spacing.s24 * 2
            : 0.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.s24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: availableHeight > 0 ? availableHeight : 0,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StateIconBadge(
                    icon: icon,
                    background: theme.colorScheme.primaryContainer,
                    foreground: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(height: Spacing.s16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(height: Spacing.s24),
                    FilledButton(
                      key: actionButtonKey,
                      onPressed: onAction,
                      child: Text(actionLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
