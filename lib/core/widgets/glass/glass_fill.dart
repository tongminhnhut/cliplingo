import 'package:cliplingo/core/theme/glass_tokens.dart';
import 'package:flutter/material.dart';

/// The painted layers shared by `GlassSurface` and `GlassCard`: tint,
/// 1 dp border and top highlight, clipped to [borderRadius]. Paints no blur
/// and no shadow; callers add those.
///
/// With [opaque] (high contrast, NFR3) it paints `colorScheme.surface` with
/// a solid `outline` border and no highlight.
class GlassFill extends StatelessWidget {
  const GlassFill({
    required this.child,
    required this.borderRadius,
    this.padding,
    this.color,
    this.opaque = false,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// Overrides the glass tint (alpha included), e.g. an active-line tint.
  final Color? color;

  final bool opaque;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = theme.glass;
    final scheme = theme.colorScheme;
    final padding = this.padding;
    final content = padding == null
        ? child
        : Padding(padding: padding, child: child);
    if (opaque) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: (color ?? scheme.surface).withValues(alpha: 1),
          borderRadius: borderRadius,
          border: Border.all(color: scheme.outline),
        ),
        child: content,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? glass.tint,
        borderRadius: borderRadius,
        border: Border.all(color: glass.border),
      ),
      // A BoxDecoration paints either a color or a gradient, so the
      // highlight is a second layer on top of the tint.
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: glass.highlight,
          borderRadius: borderRadius,
        ),
        child: content,
      ),
    );
  }
}
