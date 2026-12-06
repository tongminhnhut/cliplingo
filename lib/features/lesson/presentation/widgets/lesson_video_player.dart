import 'dart:io';

import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:cliplingo/core/widgets/glass/glass_surface.dart';
import 'package:cliplingo/core/widgets/video/double_tap_seek_layer.dart';
import 'package:cliplingo/core/widgets/video/fixed_aspect_video_frame.dart';
import 'package:cliplingo/core/widgets/video/seek_buttons.dart';
import 'package:cliplingo/core/widgets/video/video_seek.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Creates the controller for a local file path. Overridable because
/// `video_player` needs a real platform channel, which widget tests don't
/// have. Declared here (not imported from `features/clip_import`) to keep
/// the features isolated (ADR-0004, ADR-0005).
typedef LessonVideoControllerFactory =
    VideoPlayerController Function(String path);

/// Default [LessonVideoControllerFactory]. `LessonView` uses it when no
/// factory is injected.
VideoPlayerController defaultLessonVideoControllerFactory(String path) =>
    VideoPlayerController.file(File(path));

/// Renders the lesson clip from a controller owned by `LessonView`
/// (TASK-004 spec NFR1, plan item #5; TASK-005 FR11, FR13, FR15): the video
/// inside a fixed 16:9 [FixedAspectVideoFrame] with a [DoubleTapSeekLayer],
/// the seek + play/pause + scrub bar row, or a "Video unavailable"
/// placeholder.
///
/// Creates, pauses and disposes nothing; `LessonView` owns the lifecycle.
class LessonVideoPlayer extends StatelessWidget {
  const LessonVideoPlayer({
    required this.controller,
    required this.unavailable,
    super.key,
  });

  /// Null while there is no controller yet.
  final VideoPlayerController? controller;

  /// No path, missing file, or the controller failed to initialize.
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final frameHeight = MediaQuery.sizeOf(context).height * 0.25;
    if (unavailable) {
      return _FrameArea(height: frameHeight, child: const _VideoUnavailable());
    }
    final controller = this.controller;
    if (controller == null) {
      return _FrameArea(
        height: frameHeight,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return _FrameArea(
            height: frameHeight,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FixedAspectVideoFrame(
              videoSize: value.size,
              height: frameHeight,
              overlay: DoubleTapSeekLayer(
                onSeek: (delta) => seekBy(controller, delta),
                backLabel: context.l10n.videoSeekBackIndicator,
                forwardLabel: context.l10n.videoSeekForwardIndicator,
                child: const SizedBox.expand(),
              ),
              child: VideoPlayer(controller),
            ),
            _LessonPlaybackControls(controller: controller, value: value),
          ],
        );
      },
    );
  }
}

/// Seek-back + play/pause + seek-forward + scrub bar for an initialized
/// [controller] (spec FR12, FR15, NFR7: every button meets the 48x48
/// minimum tap target). Laid out in one glass control row (review.md round
/// 2, m4; TASK-005 "Design -> Layout notes") so the whole cluster stays
/// compact, leaving more room for the video in landscape.
class _LessonPlaybackControls extends StatelessWidget {
  const _LessonPlaybackControls({
    required this.controller,
    required this.value,
  });

  final VideoPlayerController controller;
  final VideoPlayerValue value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isPlaying = value.isPlaying;
    final label = isPlaying ? l10n.lessonPause : l10n.lessonPlay;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.s12),
      child: GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.s8),
        child: Row(
          children: [
            SeekButtons.back(
              label: l10n.videoSeekBack,
              onPressed: () => seekBy(controller, -kSeekStep),
            ),
            IconButton(
              tooltip: label,
              iconSize: Spacing.s32,
              icon: Icon(
                isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled,
                color: theme.colorScheme.primary,
              ),
              onPressed: isPlaying ? controller.pause : controller.play,
            ),
            SeekButtons.forward(
              label: l10n.videoSeekForward,
              onPressed: () => seekBy(controller, kSeekStep),
            ),
            Expanded(
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: Spacing.s24),
                colors: VideoProgressColors(
                  playedColor: theme.colorScheme.primary,
                  bufferedColor: theme.colorScheme.primary.withValues(
                    alpha: 0.35,
                  ),
                  backgroundColor: theme.colorScheme.outlineVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Same solid-black frame area as [FixedAspectVideoFrame], used while the
/// video is unavailable or still loading so the placeholder doesn't flash a
/// different background.
class _FrameArea extends StatelessWidget {
  const _FrameArea({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: SizedBox(width: double.infinity, height: height, child: child),
    );
  }
}

class _VideoUnavailable extends StatelessWidget {
  const _VideoUnavailable();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: GlassCard(
          margin: const EdgeInsets.all(Spacing.s16),
          padding: const EdgeInsets.all(Spacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.videocam_off_outlined,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: Spacing.s8),
              Text(
                context.l10n.lessonVideoUnavailable,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
