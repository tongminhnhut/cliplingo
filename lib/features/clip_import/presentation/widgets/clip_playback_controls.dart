import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_duration_format.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Play/pause button, scrub bar and position/duration text for an
/// initialized [controller] (FR4, NFR5).
class ClipPlaybackControls extends StatelessWidget {
  const ClipPlaybackControls({
    required this.controller,
    required this.value,
    super.key,
  });

  static const playPauseButtonKey = Key('clip_preview_play_pause');

  final VideoPlayerController controller;
  final VideoPlayerValue value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isPlaying = value.isPlaying;
    final label = isPlaying ? l10n.clipImportPause : l10n.clipImportPlay;
    return Column(
      children: [
        VideoProgressIndicator(
          controller,
          allowScrubbing: true,
          // `VideoScrubber` sizes its tap/drag area from this padding, so
          // this keeps the scrub bar's hit area >= Spacing.minTapTarget
          // (NFR5) while the visual bar itself stays thin.
          padding: const EdgeInsets.symmetric(vertical: Spacing.s24),
        ),
        const SizedBox(height: Spacing.s4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Semantics(
              button: true,
              label: label,
              child: IconButton(
                key: playPauseButtonKey,
                tooltip: label,
                iconSize: Spacing.s32,
                icon: Icon(
                  isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_filled,
                ),
                onPressed: isPlaying ? controller.pause : controller.play,
              ),
            ),
            const SizedBox(width: Spacing.s8),
            Text(
              l10n.clipImportPlaybackPosition(
                formatClipDuration(value.position),
                formatClipDuration(value.duration),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
