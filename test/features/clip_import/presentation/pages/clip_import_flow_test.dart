// Full-stack flow test for AC12/AC13: mocked repository -> real
// ClipImportCubit -> real ClipImportView -> real GoRouter -> real
// LessonPage (with a LessonCubit factory over stub repositories in get_it).
//
// `ClipPreviewPlayer` has no injection point reachable from `ClipImportView`
// / `ClipImportPage` (see handoff.md gap noted by test-engineer), so this
// test cannot pass a fake `VideoControllerFactory` the way
// `clip_preview_player_test.dart` does. Instead it swaps the lower-level
// `VideoPlayerPlatform.instance` seam (the officially supported way to avoid
// touching real platform channels in `video_player` tests) so the *real*
// `ClipPreviewPlayer` initializes deterministically and reports a real
// duration through the real `onInitialized` callback, exactly like
// production. No MethodChannel, timer, or real clock is touched: `play()`
// is never tapped in this test, so the controller's internal polling
// `Timer` is never created.
import 'package:cliplingo/app/app_routes.dart';
import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/core/widgets/empty_view.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/clip_import/presentation/pages/clip_import_page.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_import_actions.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_playback_controls.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_source.dart';
import 'package:cliplingo/features/lesson/domain/entities/timed_transcript.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/saved_lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/transcription_repository.dart';
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:cliplingo/features/lesson/presentation/pages/lesson_page.dart';
import 'package:cliplingo/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../../../helpers/mocks.dart';

/// Minimal fake that makes every real [ClipPreviewPlayer] in this test
/// initialize successfully and report [initializedDuration], without a
/// platform channel. Only the calls this flow actually makes are
/// implemented; anything else still throws `UnimplementedError` from the
/// base class, which would fail the test loudly instead of hanging.
class _FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  _FakeVideoPlayerPlatform(this.initializedDuration);

  final Duration initializedDuration;
  int _nextPlayerId = 0;

  /// Records every `pause(playerId)` call so tests can assert the player
  /// was actually paused (AC12, NFR3), not just that navigation happened.
  final List<int> pauseCalls = [];

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async =>
      _nextPlayerId++;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: initializedDuration,
      size: const Size(1920, 1080),
    ),
  );

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> pause(int playerId) async {
    pauseCalls.add(playerId);
  }

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}

/// Stub so the real [LessonPage] can build without network access. An
/// empty transcript means "no speech": no lesson call is made.
class _StubTranscriptionRepository implements TranscriptionRepository {
  @override
  Future<Result<TimedTranscript>> transcribe(
    String clipPath, {
    CancellationSignal? cancellation,
    void Function(TranscriptionProgress)? onProgress,
  }) async => const Ok(TimedTranscript(segments: []));
}

/// Never reached in this flow (empty transcript); present so the
/// [LessonCubit] factory can be built.
class _StubLessonRepository implements LessonRepository {
  @override
  Future<Result<ClipLesson>> generateLesson(
    List<TranscriptSegment> segments, {
    CancellationSignal? cancellation,
  }) async => const Ok(ClipLesson(lines: [], vocabulary: []));
}

class _StubSavedLessons extends Fake implements SavedLessonRepository {
  @override
  Future<Result<String>> fingerprintOf(String clipPath) async =>
      const Err(LocalStorageFailure());
}

void main() {
  const clipA = ImportedClip(
    path: '/cache/a.mp4',
    name: 'a.mp4',
    sizeBytes: 1024 * 1024,
    extension: 'mp4',
  );
  const withinLimitDuration = Duration(seconds: 90);

  late MockClipImportRepository repository;
  late ClipImportCubit cubit;
  late VideoPlayerPlatform originalPlatform;

  setUp(() {
    repository = MockClipImportRepository();
    cubit = ClipImportCubit(repository);
    originalPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _FakeVideoPlayerPlatform(
      withinLimitDuration,
    );
    getIt.registerFactoryParam<LessonCubit, LessonSource, void>(
      (source, _) => LessonCubit(
        transcriptionRepository: _StubTranscriptionRepository(),
        lessonRepository: _StubLessonRepository(),
        source: source,
        savedLessonRepository: _StubSavedLessons(),
      ),
    );
  });

  tearDown(() async {
    VideoPlayerPlatform.instance = originalPlatform;
    await cubit.close();
    await getIt.reset();
  });

  GoRouter buildRouter() => GoRouter(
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
        path: AppRoutes.clipLesson,
        builder: (context, state) {
          final clip = state.extra as ImportedClip?;
          return LessonPage(
            source: ImportedClipSource(
              clipPath: clip?.path,
              displayName: clip?.name ?? '',
            ),
          );
        },
      ),
    ],
  );

  Future<void> pumpApp(WidgetTester tester, GoRouter router) =>
      tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );

  testWidgets(
    'pick -> selected -> confirm -> LessonPage -> back -> same clip '
    '(AC12, AC13)',
    (tester) async {
      when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok(clipA));

      // NFR6: portrait is the primary orientation. A portrait phone gives
      // the real 16:9 player enough height; the default 800x600 test
      // surface is landscape-shaped and overflows (see the bug noted in
      // handoff.md).
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = buildRouter();
      await pumpApp(tester, router);
      await tester.pump();

      // AC1: empty state before anything is picked.
      expect(find.byType(EmptyView), findsOneWidget);

      // Tap "Choose a clip" -> repository returns clipA -> selected.
      await tester.tap(find.byKey(EmptyView.actionButtonKey));
      await tester.pump();
      await tester.pump();

      expect(find.byType(ClipPreviewPlayer), findsOneWidget);
      verify(() => repository.pickClip()).called(1);

      // The real player initializes via the fake platform and reports the
      // duration through the real onInitialized -> cubit.previewLoaded
      // wiring, enabling "Use this clip" (FR4).
      await tester.pump();
      await tester.pump();
      expect(cubit.state.status, ClipImportStatus.selected);
      expect(cubit.state.duration, withinLimitDuration);

      final useButtonBeforeConfirm = tester.widget<FilledButton>(
        find.byKey(ClipImportActions.useClipButtonKey),
      );
      expect(useButtonBeforeConfirm.onPressed, isNotNull);

      // AC12: confirm navigates to the next-step screen with the same clip.
      await tester.tap(find.byKey(ClipImportActions.useClipButtonKey));
      await tester.pump();
      await tester.pump();

      expect(find.byType(LessonPage), findsOneWidget);
      expect(
        tester.widget<LessonPage>(find.byType(LessonPage)).source,
        ImportedClipSource(clipPath: clipA.path, displayName: clipA.name),
      );

      // AC13: going back shows the Import screen with the same clip still
      // selected, and confirming again navigates again.
      router.pop();
      await tester.pump();
      await tester.pump();

      expect(find.byType(LessonPage), findsNothing);
      expect(find.byType(ClipPreviewPlayer), findsOneWidget);
      expect(cubit.state.status, ClipImportStatus.selected);
      expect(cubit.state.clip, clipA);

      await tester.tap(find.byKey(ClipImportActions.useClipButtonKey));
      await tester.pump();
      await tester.pump();

      expect(find.byType(LessonPage), findsOneWidget);
      expect(
        tester.widget<LessonPage>(find.byType(LessonPage)).source,
        ImportedClipSource(clipPath: clipA.path, displayName: clipA.name),
      );
    },
  );

  testWidgets(
    'pauses the player before navigating away on "Use this clip" '
    '(AC12, NFR3)',
    (tester) async {
      when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok(clipA));
      final fakePlatform =
          VideoPlayerPlatform.instance as _FakeVideoPlayerPlatform;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = buildRouter();
      await pumpApp(tester, router);
      await tester.pump();

      await tester.tap(find.byKey(EmptyView.actionButtonKey));
      await tester.pump();
      await tester.pump();
      // Let the fake platform's `initialized` event land.
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(ClipPlaybackControls.playPauseButtonKey),
        findsOneWidget,
      );
      // `video_player`'s own `_applyPlayPause()` sends one `pause` call as
      // part of normal initialization (it starts every controller paused),
      // so there is already exactly one recorded call at this point. The
      // regression this test guards against is a *missing* pause call on
      // confirm, so it compares counts before/after rather than asserting
      // zero calls here.
      final pauseCallsAfterInit = fakePlatform.pauseCalls.length;

      // Start playback so there is something to actually pause.
      await tester.tap(find.byKey(ClipPlaybackControls.playPauseButtonKey));
      await tester.pump();
      expect(fakePlatform.pauseCalls.length, pauseCallsAfterInit);

      // AC12/NFR3: confirming pauses the player (and only then navigates).
      await tester.tap(find.byKey(ClipImportActions.useClipButtonKey));
      await tester.pump();
      await tester.pump();

      expect(
        fakePlatform.pauseCalls.length,
        greaterThan(pauseCallsAfterInit),
        reason:
            'Expected ClipPreviewPlayerState.pause() to call the platform '
            'pause() before navigating to the next-step screen on confirm.',
      );
      expect(find.byType(LessonPage), findsOneWidget);
    },
  );

  // Regression test for the overflow bug reported by test-engineer
  // (handoff.md #9): ClipImportSelected's Column(player + info card +
  // actions) used to rely on an unbounded `Expanded` around the player, so
  // once a clip actually initialized (16:9, real duration) the column
  // overflowed on any viewport where width is large relative to the
  // remaining height after the AppBar/info/actions (e.g. landscape phones,
  // tablets, or this 800x600 default test surface). Fixed by letting the
  // column take its natural height and wrapping it in a
  // `SingleChildScrollView` (see ClipImportSelected).
  testWidgets(
    'the selected-clip layout does not overflow on a landscape/short '
    'viewport once the player has actually initialized',
    (tester) async {
      when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok(clipA));

      // Deliberately keep the default (800x600, landscape-shaped) test
      // surface instead of the portrait phone size used by the test above.
      final router = buildRouter();
      await pumpApp(tester, router);
      await tester.pump();

      await tester.tap(find.byKey(EmptyView.actionButtonKey));
      await tester.pump();
      await tester.pump();
      // Let the fake platform's `initialized` event land and the player
      // render its full AspectRatio + controls layout.
      await tester.pump();
      await tester.pump();

      // No layout exception, and the full selected-clip UI is still there.
      expect(tester.takeException(), isNull);
      expect(find.byType(ClipPreviewPlayer), findsOneWidget);
      expect(find.byKey(ClipImportActions.useClipButtonKey), findsOneWidget);
    },
  );
}
