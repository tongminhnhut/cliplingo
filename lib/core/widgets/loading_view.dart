import 'package:flutter/material.dart';

/// Full-area loading indicator (palette color from the theme). In tests use
/// `pump()`, not `pumpAndSettle()`.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(strokeCap: StrokeCap.round),
    );
  }
}
