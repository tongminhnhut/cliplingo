import 'dart:async';

import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/video/video_seek.dart';
import 'package:flutter/material.dart';

/// Double-tap zones over a video frame: the left half seeks `-step`, the
/// right half seeks `+step` (FR13, AC21-AC23). Shows a fading "-10s"/"+10s"
/// indicator on the tapped half on a dark scrim, honouring
/// `MediaQuery.disableAnimations` (NFR5).
///
/// A no-op (gesture inert, no indicator) while [enabled] is false, so
/// callers can disable it until the controller initializes (AC23). Never
/// wrap the control bar or scrub bar in this layer (R6): pass it as
/// `FixedAspectVideoFrame.overlay` so the tap zones and indicator cover the
/// whole 16:9 frame at its real size, not `FixedAspectVideoFrame.child`
/// (which is scaled down inside the frame's `FittedBox`, review.md round 1
/// B1).
class DoubleTapSeekLayer extends StatefulWidget {
  const DoubleTapSeekLayer({
    required this.onSeek,
    required this.child,
    this.enabled = true,
    this.step = kSeekStep,
    this.backLabel,
    this.forwardLabel,
    super.key,
  });

  /// Called with the signed delta to seek by (negative = back).
  final ValueChanged<Duration> onSeek;

  final Widget child;

  /// When false, double-taps are ignored and no indicator is shown (AC23).
  final bool enabled;

  final Duration step;

  /// Localized indicator text, e.g. "-10s" / "+10s". Falls back to a plain
  /// `"-${step.inSeconds}s"` / `"+${step.inSeconds}s"` when the caller does
  /// not pass a localized string.
  final String? backLabel;
  final String? forwardLabel;

  @override
  State<DoubleTapSeekLayer> createState() => _DoubleTapSeekLayerState();
}

enum _SeekSide { left, right }

class _DoubleTapSeekLayerState extends State<DoubleTapSeekLayer> {
  _SeekSide? _indicatorSide;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _handleDoubleTap(_SeekSide side) {
    if (!widget.enabled) return;
    widget.onSeek(side == _SeekSide.left ? -widget.step : widget.step);
    _hideTimer?.cancel();
    setState(() => _indicatorSide = side);
    // Always hold the indicator visible for ~600ms (FR13, NFR5): under
    // `disableAnimations` only the fade transition itself is skipped (see
    // `_SeekIndicator`'s `AnimatedOpacity` duration below), not the whole
    // visibility window — a zero-duration timer would fire before the
    // "visible" frame is ever painted, so the indicator would never show
    // (review.md round 1, M1).
    _hideTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _indicatorSide = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final backLabel = widget.backLabel ?? '-${widget.step.inSeconds}s';
    final forwardLabel = widget.forwardLabel ?? '+${widget.step.inSeconds}s';
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _SeekZone(
                  enabled: widget.enabled,
                  onDoubleTap: () => _handleDoubleTap(_SeekSide.left),
                  indicator: _SeekIndicator(
                    visible: _indicatorSide == _SeekSide.left,
                    icon: Icons.fast_rewind,
                    label: backLabel,
                    disableAnimations: disableAnimations,
                  ),
                ),
              ),
              Expanded(
                child: _SeekZone(
                  enabled: widget.enabled,
                  onDoubleTap: () => _handleDoubleTap(_SeekSide.right),
                  indicator: _SeekIndicator(
                    visible: _indicatorSide == _SeekSide.right,
                    icon: Icons.fast_forward,
                    label: forwardLabel,
                    disableAnimations: disableAnimations,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SeekZone extends StatelessWidget {
  const _SeekZone({
    required this.enabled,
    required this.onDoubleTap,
    required this.indicator,
  });

  final bool enabled;
  final VoidCallback onDoubleTap;
  final Widget indicator;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: enabled ? onDoubleTap : null,
      child: SizedBox.expand(child: indicator),
    );
  }
}

/// Translucent dark half-circle indicator with an icon and "-10s"/"+10s"
/// text, white on a >=60% black scrim so it stays >=3:1 on any frame
/// (NFR1).
class _SeekIndicator extends StatelessWidget {
  const _SeekIndicator({
    required this.visible,
    required this.icon,
    required this.label,
    required this.disableAnimations,
  });

  final bool visible;
  final IconData icon;
  final String label;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: Container(
            padding: const EdgeInsets.all(Spacing.s16),
            decoration: const BoxDecoration(
              color: Color(0x99000000),
              shape: BoxShape.circle,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white),
                const SizedBox(height: Spacing.s4),
                Text(label, style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
