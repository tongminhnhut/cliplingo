import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Full-width frame around [child] (a `VideoPlayer`), fitted without
/// cropping (FR9-FR11, AC13-AC15, AC17): the frame stretches to the full
/// available width at [height], and the video is centered and scaled to
/// fit inside it (`BoxFit.contain`), so portrait clips are pillarboxed and
/// very wide clips are letterboxed. The bars are transparent.
///
/// Used on both the Import preview and the Lesson player, so it lives in
/// `core/` (NFR7, ADR-0004/0005).
class FixedAspectVideoFrame extends StatelessWidget {
  const FixedAspectVideoFrame({
    required this.videoSize,
    required this.child,
    this.height,
    this.overlay,
    super.key,
  });

  /// Natural size of [child] (e.g. `controller.value.size`), used to fit it
  /// inside the frame without cropping (FR10).
  final Size videoSize;

  final Widget child;

  /// The frame's height (e.g. ~25% of the viewport). The frame always
  /// stretches to the full available width.
  final double? height;

  /// Drawn at the frame's real (unscaled) size, over the fitted picture
  /// and its surrounding space (review.md round 1, B1). Use this for
  /// anything that must cover the *whole* frame and stay legible at the
  /// frame's own scale, e.g. `DoubleTapSeekLayer` — passing it as [child]
  /// would lay it out at the video's native pixel size and shrink it along
  /// with the picture.
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).glass;
    final hasVideoSize = videoSize.width > 0 && videoSize.height > 0;
    final frame = Stack(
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
    );
    return SizedBox(width: double.infinity, height: height, child: frame);
  }
}
