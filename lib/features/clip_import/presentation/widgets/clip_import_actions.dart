import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Primary "Use this clip" and secondary "Choose another" actions (FR4, FR5).
class ClipImportActions extends StatelessWidget {
  const ClipImportActions({
    required this.canConfirm,
    required this.onUseClip,
    required this.onChooseAnother,
    super.key,
  });

  static const useClipButtonKey = Key('clip_import_use_button');
  static const chooseAnotherButtonKey = Key(
    'clip_import_choose_another_button',
  );

  /// Enabled only once the duration has been checked (FR4).
  final bool canConfirm;
  final VoidCallback onUseClip;
  final VoidCallback onChooseAnother;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(Spacing.s16),
      child: Column(
        children: [
          FilledButton(
            key: useClipButtonKey,
            onPressed: canConfirm ? onUseClip : null,
            child: Text(l10n.clipImportUseButton),
          ),
          const SizedBox(height: Spacing.s8),
          OutlinedButton(
            key: chooseAnotherButtonKey,
            onPressed: onChooseAnother,
            child: Text(l10n.clipImportChooseAnotherButton),
          ),
        ],
      ),
    );
  }
}
