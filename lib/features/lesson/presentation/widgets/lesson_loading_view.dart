import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Spinner + a localized phase [message] (e.g. "Transcribing…",
/// TASK-004 spec AC2).
class LessonLoadingView extends StatelessWidget {
  const LessonLoadingView({required this.message, super.key});

  /// Already localized.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: Spacing.s16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
