import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/glass/glass_background.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_choose_clip_bar.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_day_section.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_empty.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Route `/` (`AppRoutes.home`), the start screen (TASK-005 FR4).
///
/// No Cubit and no data source in TASK-005 (FR7): it always passes
/// `days: const []`, so Home shows its empty state. TASK-006 adds a
/// `HomeCubit` here and maps its state onto [HomeView].
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return HomeView(
      days: const [],
      onChooseClip: () => context.push(AppRoutes.importClip),
    );
  }
}

/// Renders learned words grouped by day (newest first) and a pinned
/// "Choose a clip" button.
///
/// With [days] empty, shows [HomeEmpty] (FR6, AC7). Otherwise, one
/// [HomeDaySection] per day, newest first (FR5, AC8). The list gets bottom
/// padding equal to the pinned [HomeChooseClipBar]'s height, via
/// `extendBody` and `MediaQuery.paddingOf`, so the last word is never
/// hidden (NFR4).
class HomeView extends StatelessWidget {
  const HomeView({required this.days, required this.onChooseClip, super.key});

  static const chooseClipButtonKey = Key('home_choose_clip_button');

  /// Newest day first. Empty -> empty state.
  final List<LearnedWordsDay> days;
  final VoidCallback onChooseClip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: AppBar(title: Text(l10n.appTitle)),
        body: SafeArea(
          bottom: false,
          child: days.isEmpty
              ? Padding(
                  // `extendBody` runs the body under `HomeChooseClipBar`, so
                  // pad the empty state above it (AC7, NFR4). `HomeEmpty`
                  // itself scrolls when it does not fit (review.md round 1,
                  // M2).
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom,
                  ),
                  child: const HomeEmpty(),
                )
              : _HomeDayList(days: days),
        ),
        bottomNavigationBar: HomeChooseClipBar(
          buttonKey: chooseClipButtonKey,
          onPressed: onChooseClip,
        ),
      ),
    );
  }
}

class _HomeDayList extends StatelessWidget {
  const _HomeDayList({required this.days});

  final List<LearnedWordsDay> days;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        0,
        Spacing.s16,
        0,
        bottomPadding + Spacing.s16,
      ),
      itemCount: days.length,
      itemBuilder: (context, index) => HomeDaySection(day: days[index]),
    );
  }
}
