import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Round tinted badge behind a state icon. Used by `EmptyView` and
/// `ErrorView` (and feature empty states that want the same look).
class StateIconBadge extends StatelessWidget {
  const StateIconBadge({
    required this.icon,
    required this.background,
    required this.foreground,
    super.key,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.8),
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s24),
        child: Icon(icon, size: 48, color: foreground),
      ),
    );
  }
}
