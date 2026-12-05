import 'dart:io';

import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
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
/// (TASK-004 spec NFR1, plan item #5): the video at its aspect ratio, the
/// play/pause + scrub bar row, or a "Video unavailable" placeholder.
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
    if (unavailable) return const _VideoUnavailable();
    final controller = this.controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const Center(child: CircularProgressIndicator());
        }
        return Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              ),
            ),
            _LessonPlaybackControls(controller: controller, value: value),
          ],
        );
      },
    );
  }
}

/// Play/pause button + scrub bar for an initialized [controller] (spec FR4,
/// NFR7: both the icon button and the scrub bar meet the 48x48 minimum tap
/// target). Laid out in one row (review.md round 2, m4) so the whole
/// cluster stays about 48-52 dp tall, leaving more room for the video in
/// landscape.
class _LessonPlaybackControls extends StatelessWidget {
  const _LessonPlaybackControls({
    required this.controller,
    required this.value,
  });

  final VideoPlayerController controller;
  final VideoPlayerValue value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isPlaying = value.isPlaying;
    final label = isPlaying ? l10n.lessonPause : l10n.lessonPlay;
    return Row(
      children: [
        IconButton(
          tooltip: label,
          iconSize: Spacing.s32,
          icon: Icon(
            isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
          ),
          onPressed: isPlaying ? controller.pause : controller.play,
        ),
        Expanded(
          child: VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: Spacing.s24),
          ),
        ),
      ],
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
        child: Container(
          margin: const EdgeInsets.all(Spacing.s16),
          padding: const EdgeInsets.all(Spacing.s24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Spacing.s12),
          ),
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
