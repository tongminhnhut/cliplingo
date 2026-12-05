import 'dart:async';

import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_content_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_loading_view.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_video_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Maximum share of the viewport height taken by the video (spec NFR7).
const double kLessonVideoMaxHeightFraction = 0.4;

/// Route `/clip/lesson`. Provides `LessonCubit` for [transcript], starts
/// generation, and renders [LessonView] (plan item #4).
class LessonPage extends StatelessWidget {
  const LessonPage({
    required this.clipPath,
    required this.transcript,
    super.key,
  });

  /// Absolute local path of the clip, used only for playback. Null when
  /// none was passed (deep link / state restoration).
  final String? clipPath;

  /// Raw transcript text. Null or blank shows "no transcript to study".
  final String? transcript;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = getIt<LessonCubit>(param1: transcript);
        // Auto-start (spec FR3). The cubit never throws to the caller.
        unawaited(cubit.generate());
        return cubit;
      },
      child: LessonView(clipPath: clipPath),
    );
  }
}

/// Video on top, lesson area (loading / content / error) below
/// (plan item #4).
class LessonView extends StatelessWidget {
  const LessonView({required this.clipPath, super.key});

  final String? clipPath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
              child: LessonVideoPlayer(clipPath: clipPath),
            ),
            const SizedBox(height: Spacing.s8),
            Expanded(
              child: BlocBuilder<LessonCubit, LessonState>(
                builder: _buildLessonArea,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonArea(BuildContext context, LessonState state) {
    final cubit = context.read<LessonCubit>();
    return switch (state.status) {
      LessonStatus.initial || LessonStatus.loading => const LessonLoadingView(),
      LessonStatus.success => LessonContentView(
        lesson: state.lesson ?? const ClipLesson(sentences: [], vocabulary: []),
      ),
      LessonStatus.failure => ErrorView(
        message: (state.failure ?? const UnknownFailure()).toMessage(
          context.l10n,
        ),
        onRetry: state.canRetry ? cubit.generate : null,
      ),
    };
  }
}
