import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Back-10s / forward-10s icon buttons placed around play/pause on both
/// players (FR12, AC18-AC20, AC23, AC25): `[back] [play/pause] [forward]`.
///
/// Callers supply the localized tooltip/semantics label (this widget stays
/// free of `AppLocalizations`, NFR7) and `null` for `onPressed` while the
/// controller is not initialized, which also disables the button (AC23).
abstract final class SeekButtons {
  static const seekBackButtonKey = Key('video_seek_back');
  static const seekForwardButtonKey = Key('video_seek_forward');

  /// "Back 10 seconds" button (`Icons.replay_10`).
  static Widget back({required String label, VoidCallback? onPressed}) {
    return _SeekIconButton(
      key: seekBackButtonKey,
      icon: Icons.replay_10,
      label: label,
      onPressed: onPressed,
    );
  }

  /// "Forward 10 seconds" button (`Icons.forward_10`).
  static Widget forward({required String label, VoidCallback? onPressed}) {
    return _SeekIconButton(
      key: seekForwardButtonKey,
      icon: Icons.forward_10,
      label: label,
      onPressed: onPressed,
    );
  }
}

class _SeekIconButton extends StatelessWidget {
  const _SeekIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      enabled: onPressed != null,
      child: IconButton(
        tooltip: label,
        iconSize: Spacing.s32,
        constraints: const BoxConstraints(
          minWidth: Spacing.minTapTarget,
          minHeight: Spacing.minTapTarget,
        ),
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
  }
}
