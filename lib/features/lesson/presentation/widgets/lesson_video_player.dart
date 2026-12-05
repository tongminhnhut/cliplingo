import 'dart:async';
import 'dart:io';

import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Creates the controller for a local file path. Overridable because
/// `video_player` needs a real platform channel, which widget tests don't
/// have. Declared here (not imported from `features/clip_import`) to keep
/// the features isolated (ADR-0004, spec Q10).
typedef LessonVideoControllerFactory =
    VideoPlayerController Function(String path);

VideoPlayerController _defaultControllerFactory(String path) =>
    VideoPlayerController.file(File(path));

/// Inline player for the lesson clip (plan item #5). Shows a "Video
/// unavailable" placeholder when [clipPath] is null, missing or cannot be
/// decoded. No autoplay; pauses when the app goes to the background.
class LessonVideoPlayer extends StatefulWidget {
  const LessonVideoPlayer({
    required this.clipPath,
    this.controllerFactory,
    super.key,
  });

  /// Null or missing file -> "Video unavailable".
  final String? clipPath;

  /// Defaults to `VideoPlayerController.file`.
  final LessonVideoControllerFactory? controllerFactory;

  @override
  State<LessonVideoPlayer> createState() => _LessonVideoPlayerState();
}

class _LessonVideoPlayerState extends State<LessonVideoPlayer>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  void _init() {
    final path = widget.clipPath;
    if (path == null || path.trim().isEmpty || !File(path).existsSync()) {
      _unavailable = true;
      return;
    }
    final factory = widget.controllerFactory ?? _defaultControllerFactory;
    final controller = factory(path);
    _controller = controller;
    unawaited(
      controller.initialize().then(
        (_) {
          if (!mounted || !identical(_controller, controller)) return;
          setState(() {});
        },
        onError: (Object _, StackTrace _) {
          if (!mounted || !identical(_controller, controller)) return;
          setState(() => _unavailable = true);
        },
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_controller?.pause());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_unavailable) return const _VideoUnavailable();
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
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
