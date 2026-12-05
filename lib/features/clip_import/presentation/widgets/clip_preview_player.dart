import 'dart:async';
import 'dart:io';

import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/video/double_tap_seek_layer.dart';
import 'package:cliplingo/core/widgets/video/fixed_aspect_video_frame.dart';
import 'package:cliplingo/core/widgets/video/video_seek.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_playback_controls.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Creates the controller for a given local file path. Overridable because
/// `video_player` needs a real platform channel, which widget tests don't
/// have (see ADR-0002 risks).
typedef VideoControllerFactory = VideoPlayerController Function(String path);

VideoPlayerController _defaultControllerFactory(String path) =>
    VideoPlayerController.file(File(path));

/// Inline preview player for the currently selected [clip] (FR4).
///
/// Reports the duration once initialized via [onInitialized] -- the Cubit
/// checks it against the limit (ADR-0002) -- or calls [onInitFailed] if the
/// platform cannot decode the file (AC11). While [showVideo] is false, or
/// until the controller has initialized, only a loading spinner is shown, so
/// an over-limit clip is never briefly visible.
class ClipPreviewPlayer extends StatefulWidget {
  const ClipPreviewPlayer({
    required this.clip,
    required this.showVideo,
    required this.onInitialized,
    required this.onInitFailed,
    this.controllerFactory = _defaultControllerFactory,
    super.key,
  });

  final ImportedClip clip;
  final bool showVideo;
  final ValueChanged<Duration> onInitialized;
  final VoidCallback onInitFailed;
  final VideoControllerFactory controllerFactory;

  @override
  State<ClipPreviewPlayer> createState() => ClipPreviewPlayerState();
}

class ClipPreviewPlayerState extends State<ClipPreviewPlayer>
    with WidgetsBindingObserver {
  late VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = _createController();
  }

  @override
  void didUpdateWidget(covariant ClipPreviewPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip.path != widget.clip.path) {
      final previous = _controller;
      setState(() => _controller = _createController());
      unawaited(previous.dispose());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_controller.pause());
    }
  }

  /// Pauses playback. Called by the View before navigating away (NFR3).
  void pause() => unawaited(_controller.pause());

  VideoPlayerController _createController() {
    final controller = widget.controllerFactory(widget.clip.path);
    var reported = false;
    unawaited(
      controller.initialize().then(
        (_) {
          if (!mounted || reported || !identical(_controller, controller)) {
            return;
          }
          reported = true;
          widget.onInitialized(controller.value.duration);
        },
        onError: (Object _, StackTrace _) {
          if (!mounted || reported || !identical(_controller, controller)) {
            return;
          }
          reported = true;
          widget.onInitFailed();
        },
      ),
    );
    return controller;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showVideo) {
      return const Center(child: CircularProgressIndicator());
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const Center(child: CircularProgressIndicator());
        }
        // Caps the frame at ~50% of the viewport height on wide/short
        // viewports (landscape, tablets), per FR9/AC15.
        final maxFrameHeight = MediaQuery.sizeOf(context).height * 0.5;
        final l10n = context.l10n;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FixedAspectVideoFrame(
              videoSize: value.size,
              maxHeight: maxFrameHeight,
              overlay: DoubleTapSeekLayer(
                onSeek: (delta) => unawaited(seekBy(_controller, delta)),
                backLabel: l10n.videoSeekBackIndicator,
                forwardLabel: l10n.videoSeekForwardIndicator,
                child: const SizedBox.expand(),
              ),
              child: VideoPlayer(_controller),
            ),
            ClipPlaybackControls(controller: _controller, value: value),
          ],
        );
      },
    );
  }
}
