import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Fixed 16:9 frame around [child] (a `VideoPlayer`), fitted without
/// cropping (FR9-FR11, AC13-AC15, AC17): portrait clips are pillarboxed,
/// clips wider than 16:9 are letterboxed. The bars are transparent.
///
/// Used on both the Import preview and the Lesson player, so it lives in
/// `core/` (NFR7, ADR-0004/0005).
class FixedAspectVideoFrame extends StatelessWidget {
  const FixedAspectVideoFrame({
    required this.videoSize,
    required this.child,
    this.frameAspectRatio = 16 / 9,
    this.maxHeight,
    this.overlay,
    super.key,
  });

  /// Natural size of [child] (e.g. `controller.value.size`), used to fit it
  /// inside the frame without cropping (FR10).
  final Size videoSize;

  final Widget child;

  /// Width-to-height ratio of the outer frame. Defaults to 16:9 (FR9).
  final double frameAspectRatio;

  /// Caps the frame height (e.g. ~50% of the viewport on Import FR9, or
  /// within the ~40% video-area cap on Lesson FR11). The width still
  /// follows [frameAspectRatio]: the frame shrinks and stays centered.
  final double? maxHeight;

  /// Drawn at the frame's real (unscaled) size, over the fitted picture
  /// and its surrounding space (review.md round 1, B1). Use this for
  /// anything that must cover the *whole* 16:9 frame and stay legible at the
  /// frame's own scale, e.g. `DoubleTapSeekLayer` — passing it as [child]
  /// would lay it out at the video's native pixel size and shrink it along
  /// with the picture.
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).glass;
    final hasVideoSize = videoSize.width > 0 && videoSize.height > 0;
    Widget frame = AspectRatio(
      aspectRatio: frameAspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasVideoSize)
            LayoutBuilder(
              builder: (context, constraints) {
                final size = applyBoxFit(
                  BoxFit.contain,
                  videoSize,
                  constraints.biggest,
                ).destination;
                return Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(glass.radius),
                    child: SizedBox.fromSize(size: size, child: child),
                  ),
                );
              },
            )
          else
            child,
          ?overlay,
        ],
      ),
    );
    final maxHeight = this.maxHeight;
    if (maxHeight != null) {
      frame = ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: frame,
      );
    }
    return Center(child: frame);
  }
}
