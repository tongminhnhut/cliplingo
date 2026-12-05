import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// The raw transcript as plain, non-selectable text in a scroll view
/// (spec FR4, A9). Line breaks from the API are kept; no formatting.
class TranscriptTextView extends StatelessWidget {
  const TranscriptTextView({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Spacing.s16),
      child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}
