import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:flutter/material.dart';

/// Empty state shown when no clip is selected yet (FR1, AC1).
class ClipImportEmpty extends StatelessWidget {
  const ClipImportEmpty({required this.onChoose, super.key});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EmptyView(
      message: l10n.clipImportEmptyMessage,
      icon: Icons.video_library_outlined,
      actionLabel: l10n.clipImportChooseButton,
      onAction: onChoose,
    );
  }
}
