import 'package:cliplingo/core/theme/glass_tokens.dart';
import 'package:cliplingo/core/widgets/glass/glass_fill.dart';
import 'package:flutter/material.dart';

/// "Glass without blur" (FR2): the `GlassSurface` look (tint, border,
/// highlight, radius, shadow) with **no** `BackdropFilter`. Use it for
/// repeated and list items: script lines, vocabulary card, Home day
/// sections, info cards (NFR2).
///
/// [color] replaces the tint (alpha included), e.g.
/// `colorScheme.primaryContainer` for the active script line. With
/// `MediaQuery.highContrastOf` on, it renders opaque (NFR3).
class GlassCard extends StatelessWidget {
  const GlassCard({
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.borderRadius,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;

  /// Defaults to `GlassTokens.radius` on every corner.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).glass;
    final radius = borderRadius ?? BorderRadius.circular(glass.radius);
    final highContrast = MediaQuery.highContrastOf(context);

    Widget card = GlassFill(
      borderRadius: radius,
      padding: padding,
      color: color,
      opaque: highContrast,
      child: child,
    );
    if (!highContrast) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: glass.shadow,
        ),
        child: card,
      );
    }
    final margin = this.margin;
    return margin == null ? card : Padding(padding: margin, child: card);
  }
}
