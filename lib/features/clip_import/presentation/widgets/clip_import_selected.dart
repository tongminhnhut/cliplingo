import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_actions.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_info_card.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Player + info + actions for a selected clip (FR4). [playerKey] lets the
/// View pause playback before navigating away (NFR3).
class ClipImportSelected extends StatelessWidget {
  const ClipImportSelected({
    required this.playerKey,
    required this.clip,
    required this.duration,
    super.key,
  });

  final GlobalKey<ClipPreviewPlayerState> playerKey;
  final ImportedClip clip;

  /// Null until the player has reported the duration.
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ClipImportCubit>();
    // The player's height is derived from the clip's aspect ratio and the
    // available width (see ClipPreviewPlayer), which can exceed the space
    // left after the info card and actions on wide/short viewports
    // (landscape, tablets, NFR6). `Expanded` previously forced it into a
    // fixed remaining height and caused a `RenderFlex overflowed` error in
    // that case. `SingleChildScrollView` + `mainAxisSize: min` lets the
    // column take its natural (finite) height and scroll instead of
    // overflowing when it does not fit, while behaving exactly as before on
    // the primary portrait layout where it always fits.
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: ClipPreviewPlayer(
              key: playerKey,
              clip: clip,
              showVideo: duration != null,
              onInitialized: cubit.previewLoaded,
              onInitFailed: cubit.previewFailed,
            ),
          ),
          ClipInfoCard(clip: clip, duration: duration),
          ClipImportActions(
            canConfirm: duration != null,
            onUseClip: cubit.confirm,
            onChooseAnother: cubit.pickClip,
          ),
        ],
      ),
    );
  }
}
