import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:flutter/material.dart';

/// Spinner + a localized phase [message] (e.g. "Transcribing…",
/// TASK-004 spec AC2). A `GlassCard` (no blur, NFR2; TASK-005 FR17).
class LessonLoadingView extends StatelessWidget {
  const LessonLoadingView({
    required this.message,
    this.progress,
    this.semanticsLabel,
    super.key,
  });

  final double? progress;
  final String? semanticsLabel;

  /// Already localized.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GlassCard(
        margin: const EdgeInsets.all(Spacing.s16),
        padding: const EdgeInsets.all(Spacing.s24),
        child: Semantics(
          label: semanticsLabel ?? message,
          value: progress == null ? null : '${(progress! * 100).round()}%',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: progress),
              const SizedBox(height: Spacing.s8),
              Text(progress == null ? '…%' : '${(progress! * 100).round()}%'),
              const SizedBox(height: Spacing.s16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
