import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_surface.dart';
import 'package:flutter/material.dart';

/// Pinned bottom action bar (FR5): a blurred `GlassSurface` with rounded
/// top corners that respects the bottom safe area.
///
/// Use it as `Scaffold.bottomNavigationBar` with `extendBody: true` so the
/// content scrolls behind the glass. The `Scaffold` then adds the bar's
/// height to the body's `MediaQuery.paddingOf(context).bottom`; give the
/// scrollable that bottom padding so the last item is never hidden (NFR4).
class GlassBottomBar extends StatelessWidget {
  const GlassBottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = Radius.circular(Theme.of(context).glass.radius);
    return GlassSurface(
      borderRadius: BorderRadius.vertical(top: radius),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          Spacing.s16,
          Spacing.s12,
          Spacing.s16,
          Spacing.s12,
        ),
        child: child,
      ),
    );
  }
}
