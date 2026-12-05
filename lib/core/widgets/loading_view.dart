import 'package:flutter/material.dart';

/// Full-area loading indicator. In tests use `pump()`, not `pumpAndSettle()`.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}
