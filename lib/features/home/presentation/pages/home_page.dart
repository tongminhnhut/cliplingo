import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/core/l10n/l10n.dart';
import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/core/widgets/glass/glass_background.dart';
import 'package:cliplingo/core/widgets/loading_view.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:cliplingo/features/home/presentation/cubit/home_cubit.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_choose_clip_bar.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_day_section.dart';
import 'package:cliplingo/features/home/presentation/widgets/home_empty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Route `/` (`AppRoutes.home`), the start screen (TASK-005 FR4).
///
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<HomeCubit>()..start(),
      child: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) => HomeView(
          state: state,
          onChooseClip: () => context.push(AppRoutes.importClip),
          onOpenLesson: (id) => context.push(AppRoutes.savedLessonPath(id)),
        ),
      ),
    );
  }
}

/// Renders learned words grouped by day (newest first) and a pinned
/// "Choose a clip" button.
///
/// With an empty history, shows [HomeEmpty] (FR6, AC7). Otherwise, one
/// [HomeDaySection] per day, newest first (FR5, AC8). Both the list and the
/// empty state get bottom padding equal to the pinned
/// [HomeChooseClipBar]'s height, via `extendBody` and `MediaQuery.paddingOf`
/// read from inside the `Scaffold` body, so the last word (or the empty
/// message) is never hidden (NFR4).
class HomeView extends StatelessWidget {
  const HomeView({
    required this.state,
    required this.onChooseClip,
    required this.onOpenLesson,
    super.key,
  });

  static const chooseClipButtonKey = Key('home_choose_clip_button');

  final HomeState state;
  final ValueChanged<int> onOpenLesson;
  final VoidCallback onChooseClip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: AppBar(
          title: Text(l10n.appTitle),
          actions: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).licensesPageTitle,
              icon: const Icon(Icons.info_outline),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
              ),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: switch (state.status) {
            HomeStatus.loading => const LoadingView(),
            HomeStatus.failure => ErrorView(
              message: state.failure!.toMessage(l10n),
            ),
            HomeStatus.ready when state.days.isEmpty => const _HomeEmptyBody(),
            HomeStatus.ready => _HomeDayList(
              days: state.days,
              onOpenLesson: onOpenLesson,
            ),
          },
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
  const _HomeDayList({required this.days, required this.onOpenLesson});
  final ValueChanged<int> onOpenLesson;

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
      itemBuilder: (context, index) =>
          HomeDaySection(day: days[index], onOpenLesson: onOpenLesson),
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
