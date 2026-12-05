import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_card.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_duration_format.dart';
import 'package:flutter/material.dart';

/// File name, size and (once known) duration of the selected clip (FR4,
/// FR16).
class ClipInfoCard extends StatelessWidget {
  const ClipInfoCard({required this.clip, required this.duration, super.key});

  final ImportedClip clip;

  /// Null until the player has reported the duration (see ADR-0002).
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final duration = this.duration;
    return GlassCard(
      margin: const EdgeInsets.symmetric(
        horizontal: Spacing.s16,
        vertical: Spacing.s8,
      ),
      padding: const EdgeInsets.all(Spacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            clip.name,
            style: theme.textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Spacing.s4),
          Text(
            l10n.clipImportFileSize(_formatMegabytes(clip.sizeBytes)),
            style: theme.textTheme.bodyMedium,
          ),
          if (duration != null) ...[
            const SizedBox(height: Spacing.s4),
            Text(
              l10n.clipImportDuration(formatClipDuration(duration)),
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

String _formatMegabytes(int bytes) {
  const bytesPerMegabyte = 1024 * 1024;
  final megabytes = bytes / bytesPerMegabyte;
  return '${megabytes.toStringAsFixed(1)} MB';
}
