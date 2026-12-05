import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:flutter/material.dart';

/// Placeholder for the step after a clip is confirmed (route `/clip/next`).
///
/// Temporary: TASK-002 replaces this route with the transcript screen and
/// this file should then be deleted, which also removes the `core` ->
/// `features/clip_import/domain` import (see ADR-0002).
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({this.clip, super.key});

  /// The confirmed clip, passed via `GoRouter` `extra`. May be null after
  /// state restoration or a deep link.
  final ImportedClip? clip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final clip = this.clip;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.comingSoonTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.construction_outlined,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: Spacing.s16),
              Text(
                l10n.comingSoonMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              if (clip != null) ...[
                const SizedBox(height: Spacing.s8),
                Text(
                  clip.name,
                  key: const Key('coming_soon_clip_name'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
