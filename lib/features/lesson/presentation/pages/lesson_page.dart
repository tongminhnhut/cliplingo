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
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_loading_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_script_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_video_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

/// Maximum share of the viewport height taken by the video (spec FR3).
const double kLessonVideoMaxHeightFraction = 0.4;

/// Route `/clip/lesson` (the study screen). Provides [LessonCubit] for
/// [clipPath] and renders [LessonView] (TASK-004 plan item #5).
class LessonPage extends StatelessWidget {
  const LessonPage({required this.clipPath, super.key});

  /// Absolute local path of the clip. Null when none was passed (deep link
  /// or state restoration): the Cubit then reports `ClipNotFoundFailure`
  /// and the video shows "Video unavailable" (spec AC20).
  final String? clipPath;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = getIt<LessonCubit>(param1: clipPath);
        // Auto-starts the pipeline (spec FR2). The cubit never throws to
        // the caller; failures are reported as state.
        unawaited(cubit.load());
        return cubit;
      },
      child: LessonView(clipPath: clipPath),
    );
  }
}

/// Video on top (owns the `VideoPlayerController`), phase area below
/// (TASK-004 plan items #5, #6).
class LessonView extends StatefulWidget {
  const LessonView({required this.clipPath, this.controllerFactory, super.key});

  final String? clipPath;

  /// Defaults to `VideoPlayerController.file`. Overridable for widget
  /// tests, which have no `video_player` platform channel.
  final LessonVideoControllerFactory? controllerFactory;

  @override
  State<LessonView> createState() => _LessonViewState();
}

class _LessonViewState extends State<LessonView> with WidgetsBindingObserver {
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
    if (path == null || path.trim().isEmpty || !File(path).existsSync()) {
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
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(context.l10n.lessonTitle)),
        body: SafeArea(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      MediaQuery.sizeOf(context).height *
                      kLessonVideoMaxHeightFraction,
                ),
                child: LessonVideoPlayer(
                  controller: _controller,
                  unavailable: _unavailable,
                ),
              ),
              const SizedBox(height: Spacing.s8),
              Expanded(
                child: BlocBuilder<LessonCubit, LessonState>(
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
      LessonStatus.initial || LessonStatus.transcribing => _ScrollableFill(
        child: LessonLoadingView(message: l10n.lessonTranscribingMessage),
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
