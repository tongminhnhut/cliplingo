import 'dart:ui' show ImageFilter;

import 'package:cliplingo/core/theme/glass_tokens.dart';
import 'package:cliplingo/core/widgets/glass/glass_fill.dart';
import 'package:flutter/material.dart';

/// Blurred liquid-glass surface (FR2): backdrop blur + tint + border +
/// highlight + soft shadow.
///
/// **Blur budget (NFR2, ADR-0006):** at most about 3 per screen, only on
/// large, mostly static surfaces (app bar, bottom bar, video control bar,
/// dialogs). Never per list item (use `GlassCard`) and never directly over
/// the video texture. Uses `BackdropFilter.grouped`, so surfaces under the
/// same `BackdropGroup` (provided by `GlassBackground`) share one backdrop.
///
/// With `MediaQuery.highContrastOf` on, it renders opaque with no blur
/// (NFR3).
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.padding,
    this.borderRadius,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Defaults to `GlassTokens.radius` on every corner.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).glass;
    final radius = borderRadius ?? BorderRadius.circular(glass.radius);
    final highContrast = MediaQuery.highContrastOf(context);

    if (highContrast) {
      return GlassFill(
        borderRadius: radius,
        padding: padding,
        opaque: true,
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: glass.shadow),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(
            sigmaX: glass.blurSigma,
            sigmaY: glass.blurSigma,
          ),
          child: GlassFill(
            borderRadius: radius,
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}
