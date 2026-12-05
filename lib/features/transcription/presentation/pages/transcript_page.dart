import 'dart:async';

import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/features/transcription/presentation/cubit/transcript_cubit.dart';
import 'package:cliplingo/features/transcription/presentation/widgets/transcript_loading_view.dart';
import 'package:cliplingo/features/transcription/presentation/widgets/transcript_text_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
      child: const TranscriptView(),
    );
  }
}

/// Renders [TranscriptState]: loading / transcript text / empty / error
/// with "Try again" (spec FR2, FR4-FR6, FR9).
class TranscriptView extends StatelessWidget {
  const TranscriptView({super.key});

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
      TranscriptStatus.success => TranscriptTextView(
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
