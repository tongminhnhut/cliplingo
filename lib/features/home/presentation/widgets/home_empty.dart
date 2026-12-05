import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:flutter/material.dart';

/// Empty state shown when no learned words exist yet (FR6, AC7).
class HomeEmpty extends StatelessWidget {
  const HomeEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.menu_book_outlined,
      message: context.l10n.homeEmptyMessage,
    );
  }
}
