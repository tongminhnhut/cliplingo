import 'dart:async';
import 'dart:io';

import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/core/widgets/glass/glass_background.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_source.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcription_progress.dart';
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_loading_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_scene_transform_card.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_script_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_video_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

/// Study a picked clip or reopen a previously generated lesson.
class LessonPage extends StatelessWidget {
  const LessonPage({required this.source, super.key});

  final LessonSource source;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(source),
      create: (_) {
        final cubit = getIt<LessonCubit>(param1: source);
        // Auto-starts the pipeline (spec FR2). The cubit never throws to
        // the caller; failures are reported as state.
        unawaited(cubit.load());
        return cubit;
      },
      child: const LessonView(),
    );
  }
}

class LessonView extends StatelessWidget {
  const LessonView({this.controllerFactory, super.key});

  final LessonVideoControllerFactory? controllerFactory;

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(context.l10n.lessonTitle)),
        body: SafeArea(
          child: Column(
            children: [
              BlocSelector<LessonCubit, LessonState, (String?, bool)>(
                selector: (state) => (
                  state.videoPath,
                  state.videoPath == null &&
                      state.status != LessonStatus.initial,
                ),
                builder: (context, media) => _LessonVideo(
                  key: ValueKey(media),
                  clipPath: media.$1,
                  unavailable: media.$2,
                  controllerFactory: controllerFactory,
                ),
              ),
              const SizedBox(height: Spacing.s8),
              BlocSelector<LessonCubit, LessonState, String>(
                selector: (state) => state.sceneTransform,
                builder: (context, sceneTransform) => sceneTransform.isEmpty
                    ? const SizedBox.shrink()
                    : LessonSceneTransformCard(text: sceneTransform),
              ),
              Expanded(
                child: BlocBuilder<LessonCubit, LessonState>(
                  buildWhen: (previous, current) =>
                      previous.status != current.status ||
                      previous.transcriptionStage !=
                          current.transcriptionStage ||
                      previous.uploadPercent != current.uploadPercent ||
                      previous.activeIndex != current.activeIndex ||
                      previous.failure != current.failure,
                  builder: _buildPhaseArea,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhaseArea(BuildContext context, LessonState state) {
    final cubit = context.read<LessonCubit>();
    final l10n = context.l10n;
    return switch (state.status) {
      LessonStatus.initial => const Center(child: CircularProgressIndicator()),
      LessonStatus.transcribing => _ScrollableFill(
        child: switch (state.transcriptionStage) {
          TranscriptionStage.preparingAudio => LessonLoadingView(
            message: l10n.lessonPreparingAudio,
            progress: 0,
          ),
          TranscriptionStage.uploading => LessonLoadingView(
            message: state.uploadPercent == null
                ? l10n.lessonUploading
                : l10n.lessonUploadingProgress(state.uploadPercent!),
            semanticsLabel: l10n.lessonUploading,
            progress: state.uploadPercent == null
                ? 0
                : state.uploadPercent! / 100,
          ),
          TranscriptionStage.processing ||
          null => LessonLoadingView(message: l10n.lessonTranscribingMessage),
        },
      ),
      LessonStatus.noSpeech => _ScrollableFill(
        child: EmptyView(message: l10n.lessonNoSpeechMessage),
      ),
      LessonStatus.transcriptionFailure => _ScrollableFill(
        child: ErrorView(
          message: (state.failure ?? const UnknownFailure()).toMessage(l10n),
          onRetry: state.canRetry ? cubit.retry : null,
        ),
      ),
      LessonStatus.generating ||
      LessonStatus.ready ||
      LessonStatus.lessonFailure => LessonScriptView(
        lines: state.lines,
        activeIndex: state.activeIndex,
        vocabulary: state.vocabulary,
        status: state.status,
        failure: state.failure,
        onRetry: cubit.retry,
      ),
    };
  }
}

/// Makes [child] scrollable inside whatever height the phase area gets, so
/// a tall loading/empty/error view (long message, 2.0x text scale,
/// landscape) never overflows (spec NFR7 / AC25, review M1) instead of
/// clipping. Centers [child] when it is shorter than the available space.
class _ScrollableFill extends StatelessWidget {
  const _ScrollableFill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _LessonVideo extends StatefulWidget {
  const _LessonVideo({
    required this.clipPath,
    required this.unavailable,
    required this.controllerFactory,
    super.key,
  });

  final String? clipPath;
  final bool unavailable;
  final LessonVideoControllerFactory? controllerFactory;

  @override
  State<_LessonVideo> createState() => _LessonVideoState();
}

class _LessonVideoState extends State<_LessonVideo>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initController();
  }

  void _initController() {
    final path = widget.clipPath;
    if (path == null) return;
    if (path.trim().isEmpty || !File(path).existsSync()) {
      _unavailable = true;
      return;
    }
    final factory =
        widget.controllerFactory ?? defaultLessonVideoControllerFactory;
    final controller = factory(path)..addListener(_onControllerUpdate);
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

  /// Feeds every position update to the Cubit (spec FR5, NFR2). The Cubit
  /// itself only emits when the active index changes.
  void _onControllerUpdate() {
    final controller = _controller;
    if (controller == null) return;
    context.read<LessonCubit>().positionChanged(controller.value.position);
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
    _controller?.removeListener(_onControllerUpdate);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LessonVideoPlayer(
    controller: _controller,
    unavailable: widget.unavailable || _unavailable,
  );
}
