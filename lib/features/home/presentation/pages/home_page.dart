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
/// [HomeDaySection] per day, newest first (FR5, AC8). Both the list and the
/// empty state get bottom padding equal to the pinned
/// [HomeChooseClipBar]'s height, via `extendBody` and `MediaQuery.paddingOf`
/// read from inside the `Scaffold` body, so the last word (or the empty
/// message) is never hidden (NFR4).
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
              ? const _HomeEmptyBody()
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

/// Pads [HomeEmpty] above the pinned [HomeChooseClipBar] (AC7, NFR4).
///
/// Must stay a separate widget (or a `Builder`) so its `build` context is
/// *inside* the `Scaffold`'s body subtree. `extendBody: true` makes the
/// `Scaffold` insert a `MediaQuery` update there with
/// `padding.bottom = max(systemInset.bottom, bottomNavigationBar height)`.
/// That update only reaches descendants of the body, not `HomeView.build`'s
/// own context (which sits above the `Scaffold`), so reading it any higher
/// up only sees the system inset and still hides content under the bar in
/// landscape at large text scales (review.md round 2, M2-r2).
class _HomeEmptyBody extends StatelessWidget {
  const _HomeEmptyBody();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: const HomeEmpty(),
    );
  }
}
