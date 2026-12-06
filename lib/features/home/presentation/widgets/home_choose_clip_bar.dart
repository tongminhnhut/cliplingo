import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_bottom_bar.dart';
import 'package:flutter/material.dart';

/// Pinned "Choose a clip" bar at the bottom of Home (FR5).
///
/// Wraps `GlassBottomBar` with a full-width `FilledButton`. The label is
/// wrapped in `Flexible` with an ellipsis so it never overflows at text
/// scale 2.0 (NFR4).
class HomeChooseClipBar extends StatelessWidget {
  const HomeChooseClipBar({
    required this.buttonKey,
    required this.onPressed,
    super.key,
  });

  final Key buttonKey;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassBottomBar(
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          key: buttonKey,
          onPressed: onPressed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.video_library_outlined),
              const SizedBox(width: Spacing.s8),
              Flexible(
                child: Text(
                  l10n.clipImportChooseButton,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
