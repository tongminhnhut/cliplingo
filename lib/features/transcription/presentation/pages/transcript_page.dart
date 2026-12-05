import 'dart:async';

import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/features/transcription/presentation/cubit/transcript_cubit.dart';
import 'package:cliplingo/features/transcription/presentation/widgets/transcript_loading_view.dart';
import 'package:cliplingo/features/transcription/presentation/widgets/transcript_text_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Route `/clip/transcript` (wired in plan item #5). Provides
/// [TranscriptCubit] for [clipPath], starts transcription, and renders
/// [TranscriptView].
class TranscriptPage extends StatelessWidget {
  const TranscriptPage({required this.clipPath, super.key});

  /// Absolute local path of the clip, or null when none was passed.
  final String? clipPath;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = getIt<TranscriptCubit>(param1: clipPath);
        // Auto-start (spec A2). The cubit never throws to the caller.
        unawaited(cubit.transcribe());
        return cubit;
      },
      child: TranscriptView(clipPath: clipPath),
    );
  }
}

/// Renders [TranscriptState]: loading / transcript text / empty / error
/// with "Try again" (spec FR2, FR4-FR6, FR9). The non-empty success branch
/// also shows the "Learn this clip" entry point into the Lesson screen
/// (spec FR1, AC1, AC5).
class TranscriptView extends StatelessWidget {
  const TranscriptView({required this.clipPath, super.key});

  static const learnButtonKey = Key('transcript_learn_button');

  /// Absolute local path of the clip, passed through to the Lesson screen
  /// for playback only.
  final String? clipPath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.transcriptTitle)),
      body: SafeArea(
        child: BlocBuilder<TranscriptCubit, TranscriptState>(
          builder: _buildBody,
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, TranscriptState state) {
    final cubit = context.read<TranscriptCubit>();
    return switch (state.status) {
      TranscriptStatus.initial ||
      TranscriptStatus.loading => const TranscriptLoadingView(),
      TranscriptStatus.success when state.isEmptyTranscript => EmptyView(
        message: context.l10n.transcriptEmptyMessage,
      ),
      TranscriptStatus.success => _TranscriptWithLearnButton(
        clipPath: clipPath,
        text: state.transcript?.text ?? '',
      ),
      TranscriptStatus.failure => ErrorView(
        message: (state.failure ?? const UnknownFailure()).toMessage(
          context.l10n,
        ),
        onRetry: cubit.transcribe,
      ),
    };
  }
}

/// The transcript text with a pinned "Learn this clip" button below it
/// (spec FR1). Only shown for a non-empty transcript (AC5).
class _TranscriptWithLearnButton extends StatelessWidget {
  const _TranscriptWithLearnButton({
    required this.clipPath,
    required this.text,
  });

  final String? clipPath;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: TranscriptTextView(text: text)),
        Padding(
          padding: const EdgeInsets.all(Spacing.s16),
          child: FilledButton(
            key: TranscriptView.learnButtonKey,
            onPressed: () => context.push(
              AppRoutes.clipLesson,
              extra: (clipPath: clipPath, transcript: text),
            ),
            child: Text(context.l10n.transcriptLearnButton),
          ),
        ),
      ],
    );
  }
}
