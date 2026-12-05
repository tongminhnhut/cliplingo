import 'package:cliplingo/core/theme/glass_tokens.dart';
import 'package:flutter/material.dart';

/// Warm gradient plus a soft brand glow behind a screen (FR2), so glass
/// surfaces have something to show through.
///
/// Wrap the page's `Scaffold` and give the `Scaffold`
/// `backgroundColor: Colors.transparent`:
///
/// ```dart
/// GlassBackground(
///   child: Scaffold(backgroundColor: Colors.transparent, ...),
/// )
/// ```
///
/// Also provides a `BackdropGroup`, so every `GlassSurface` on the screen
/// shares one backdrop (NFR2).
class GlassBackground extends StatelessWidget {
  const GlassBackground({required this.child, super.key});

  /// Opacity of the brand glow. Contrast in ADR-0006 is computed with
  /// this value; do not raise it without re-checking.
  static const double glowOpacity = 0.08;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).glass;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: glass.backgroundGradient),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.9, -0.85),
            radius: 1.1,
            colors: [
              glass.brand.withValues(alpha: glowOpacity),
              glass.brand.withValues(alpha: 0),
            ],
          ),
        ),
        child: BackdropGroup(child: child),
      ),
    );
  }
}
