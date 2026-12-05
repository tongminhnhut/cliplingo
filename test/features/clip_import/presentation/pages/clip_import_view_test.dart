import 'package:bloc_test/bloc_test.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/core/widgets/error_view.dart';
import 'package:cliplingo/core/widgets/loading_view.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_actions.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_info_card.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:cliplingo/l10n/gen/app_localizations.dart';
import 'package:cliplingo/l10n/gen/app_localizations_en.dart';
import 'package:cliplingo/l10n/gen/app_localizations_vi.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

void main() {
  late MockClipImportCubit cubit;

  const clipA = ImportedClip(
    path: '/cache/a.mp4',
    name: 'a.mp4',
    sizeBytes: 1024 * 1024,
    extension: 'mp4',
  );
  const withinLimit = Duration(seconds: 90);

  setUp(() => cubit = MockClipImportCubit());

  Future<void> pumpView(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) => tester.pumpApp(
    BlocProvider<ClipImportCubit>.value(
      value: cubit,
      child: const ClipImportView(),
    ),
    locale: locale,
  );

  testWidgets('shows ClipImportEmpty on the initial state', (tester) async {
    when(() => cubit.state).thenReturn(const ClipImportState());
    await pumpView(tester);

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.byType(LoadingView), findsNothing);
  });

  testWidgets('tapping "Choose a clip" calls pickClip', (tester) async {
    when(() => cubit.state).thenReturn(const ClipImportState());
    when(() => cubit.pickClip()).thenAnswer((_) async {});
    await pumpView(tester);

    await tester.tap(find.byKey(EmptyView.actionButtonKey));

    verify(() => cubit.pickClip()).called(1);
  });

  testWidgets('shows LoadingView while picking', (tester) async {
    when(
      () => cubit.state,
    ).thenReturn(const ClipImportState(status: ClipImportStatus.picking));
    await pumpView(tester);

    expect(find.byType(LoadingView), findsOneWidget);
  });

  testWidgets('shows ErrorView with "Try again" for a generic failure', (
    tester,
  ) async {
    when(() => cubit.state).thenReturn(
      const ClipImportState(
        status: ClipImportStatus.failure,
        failure: UnsupportedClipFailure(),
      ),
    );
    when(() => cubit.pickClip()).thenAnswer((_) async {});
    await pumpView(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    await tester.tap(find.byKey(ErrorView.retryButtonKey));
    verify(() => cubit.pickClip()).called(1);
  });

  testWidgets(
    'shows "Choose another" (not the generic "Try again") as the retry '
    'label for UnplayableClipFailure, and tapping it calls pickClip',
    (tester) async {
      when(() => cubit.state).thenReturn(
        const ClipImportState(
          status: ClipImportStatus.failure,
          failure: UnplayableClipFailure(),
        ),
      );
      when(() => cubit.pickClip()).thenAnswer((_) async {});
      await pumpView(tester);

      final en = AppLocalizationsEn();
      // The real label text, not just "some non-null label" -- a regression
      // that fell back to the generic "Try again" would slip past a weaker
      // `isNotNull` check.
      expect(find.text(en.clipImportChooseAnotherButton), findsOneWidget);
      expect(find.text(en.actionTryAgain), findsNothing);

      await tester.tap(find.byKey(ErrorView.retryButtonKey));
      verify(() => cubit.pickClip()).called(1);
    },
  );

  testWidgets(
    'shows the error view with "Try again" and no player for '
    'ClipExceedsLimitFailure',
    (tester) async {
      when(() => cubit.state).thenReturn(
        const ClipImportState(
          status: ClipImportStatus.failure,
          failure: ClipExceedsLimitFailure(),
        ),
      );
      await pumpView(tester);

      final en = AppLocalizationsEn();
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.text(en.errorClipExceedsLimit), findsOneWidget);
      expect(find.text(en.actionTryAgain), findsOneWidget);
      expect(find.text(en.clipImportChooseAnotherButton), findsNothing);
      expect(find.byType(ClipPreviewPlayer), findsNothing);
      expect(find.byKey(ClipImportActions.useClipButtonKey), findsNothing);
    },
  );

  testWidgets(
    'renders the empty state in Vietnamese when the device locale is vi '
    '(AC14)',
    (tester) async {
      when(() => cubit.state).thenReturn(const ClipImportState());
      await pumpView(tester, locale: const Locale('vi'));

      final vi = AppLocalizationsVi();
      expect(find.text(vi.clipImportTitle), findsOneWidget);
      expect(find.text(vi.clipImportEmptyMessage), findsOneWidget);
      expect(find.text(vi.clipImportChooseButton), findsOneWidget);

      // No English copy should have leaked through.
      final en = AppLocalizationsEn();
      expect(find.text(en.clipImportChooseButton), findsNothing);
    },
  );

  testWidgets('shows the player, info card and disabled "Use this clip" '
      'before the duration is known', (tester) async {
    when(() => cubit.state).thenReturn(
      const ClipImportState(status: ClipImportStatus.selected, clip: clipA),
    );
    await pumpView(tester);
    await tester.pump();

    expect(find.byType(ClipPreviewPlayer), findsOneWidget);
    expect(find.byType(ClipInfoCard), findsOneWidget);
    final useButton = tester.widget<FilledButton>(
      find.byKey(ClipImportActions.useClipButtonKey),
    );
    expect(useButton.onPressed, isNull);
  });

  testWidgets('enables "Use this clip" once the duration is known and '
      'calls confirm on tap', (tester) async {
    when(() => cubit.state).thenReturn(
      const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
    );
    when(() => cubit.confirm()).thenAnswer((_) {});
    await pumpView(tester);
    await tester.pump();

    await tester.tap(find.byKey(ClipImportActions.useClipButtonKey));
    verify(() => cubit.confirm()).called(1);
  });

  testWidgets('tapping "Choose another" calls pickClip', (tester) async {
    when(() => cubit.state).thenReturn(
      const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
    );
    when(() => cubit.pickClip()).thenAnswer((_) async {});
    await pumpView(tester);
    await tester.pump();

    await tester.tap(find.byKey(ClipImportActions.chooseAnotherButtonKey));
    verify(() => cubit.pickClip()).called(1);
  });

  testWidgets(
    'navigates to /clip/transcript and calls confirmationHandled when '
    'confirmed',
    (tester) async {
      const selected = ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      );
      final states = Stream.fromIterable([
        selected.copyWith(status: ClipImportStatus.confirmed),
      ]);
      whenListen(cubit, states, initialState: selected);
      when(() => cubit.confirmationHandled()).thenAnswer((_) {});

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => BlocProvider<ClipImportCubit>.value(
              value: cubit,
              child: const ClipImportView(),
            ),
          ),
          GoRoute(
            path: '/clip/transcript',
            builder: (context, state) => Text(
              'next:${(state.extra as ImportedClip?)?.name}',
              key: const Key('next_step_screen'),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('next_step_screen')), findsOneWidget);
      expect(find.text('next:a.mp4'), findsOneWidget);
      verifyNever(() => cubit.confirmationHandled());

      // confirmationHandled() is only called once the user comes back
      // from the next-step route (AC13), i.e. when `push` resolves.
      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      verify(() => cubit.confirmationHandled()).called(1);
    },
  );
}
