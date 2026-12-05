import 'dart:io';

import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_playback_controls.dart';
import 'package:cliplingo/features/clip_import/presentation/widgets/clip_preview_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import '../../../../helpers/pump_app.dart';

/// A [VideoPlayerController] that never touches a platform channel, so it
/// works in widget tests (see ADR-0002 risks / plan item #8).
class FakeVideoPlayerController extends VideoPlayerController {
  FakeVideoPlayerController({
    this.failInit = false,
    Duration duration = const Duration(seconds: 30),
  }) : _duration = duration,
       super.file(File('fake.mp4'));

  final bool failInit;
  final Duration _duration;
  int initializeCalls = 0;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    if (failInit) {
      throw PlatformException(code: 'init_failed');
    }
    value = VideoPlayerValue(
      duration: _duration,
      size: const Size(1920, 1080),
      isInitialized: true,
    );
  }

  @override
  Future<void> play() async {
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}

void main() {
  const clipA = ImportedClip(
    path: '/cache/a.mp4',
    name: 'a.mp4',
    sizeBytes: 1024,
    extension: 'mp4',
  );
  const clipB = ImportedClip(
    path: '/cache/b.mov',
    name: 'b.mov',
    sizeBytes: 2048,
    extension: 'mov',
  );

  testWidgets('shows only a spinner while showVideo is false', (
    tester,
  ) async {
    final controller = FakeVideoPlayerController();
    await tester.pumpApp(
      ClipPreviewPlayer(
        clip: clipA,
        showVideo: false,
        onInitialized: (_) {},
        onInitFailed: () {},
        controllerFactory: (_) => controller,
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(VideoPlayer), findsNothing);
  });

  testWidgets('reports the duration and shows the player once initialized', (
    tester,
  ) async {
    final controller = FakeVideoPlayerController(
      duration: const Duration(seconds: 42),
    );
    Duration? reported;
    await tester.pumpApp(
      ClipPreviewPlayer(
        clip: clipA,
        showVideo: true,
        onInitialized: (d) => reported = d,
        onInitFailed: () {},
        controllerFactory: (_) => controller,
      ),
    );
    await tester.pump();

    expect(reported, const Duration(seconds: 42));
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byType(ClipPlaybackControls), findsOneWidget);
  });

  testWidgets('calls onInitFailed when the controller fails to initialize', (
    tester,
  ) async {
    final controller = FakeVideoPlayerController(failInit: true);
    var failed = false;
    await tester.pumpApp(
      ClipPreviewPlayer(
        clip: clipA,
        showVideo: true,
        onInitialized: (_) {},
        onInitFailed: () => failed = true,
        controllerFactory: (_) => controller,
      ),
    );
    await tester.pump();

    expect(failed, isTrue);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('play/pause button toggles playback', (tester) async {
    final controller = FakeVideoPlayerController();
    await tester.pumpApp(
      ClipPreviewPlayer(
        clip: clipA,
        showVideo: true,
        onInitialized: (_) {},
        onInitFailed: () {},
        controllerFactory: (_) => controller,
      ),
    );
    await tester.pump();

    expect(controller.value.isPlaying, isFalse);
    await tester.tap(find.byKey(ClipPlaybackControls.playPauseButtonKey));
    await tester.pump();
    expect(controller.value.isPlaying, isTrue);

    await tester.tap(find.byKey(ClipPlaybackControls.playPauseButtonKey));
    await tester.pump();
    expect(controller.value.isPlaying, isFalse);
  });

  testWidgets('disposes the old controller and creates a new one when the '
      'clip changes', (tester) async {
    final controllerA = FakeVideoPlayerController();
    final controllerB = FakeVideoPlayerController();
    var factoryCalls = 0;

    Widget buildFor(ImportedClip clip) => ClipPreviewPlayer(
      clip: clip,
      showVideo: true,
      onInitialized: (_) {},
      onInitFailed: () {},
      controllerFactory: (_) {
        factoryCalls++;
        return factoryCalls == 1 ? controllerA : controllerB;
      },
    );

    await tester.pumpApp(buildFor(clipA));
    await tester.pump();
    expect(factoryCalls, 1);

    await tester.pumpApp(buildFor(clipB));
    await tester.pump();

    expect(factoryCalls, 2);
    expect(controllerA.disposed, isTrue);
    expect(controllerB.disposed, isFalse);
  });

  testWidgets('pause() on the state pauses playback', (tester) async {
    final controller = FakeVideoPlayerController();
    final key = GlobalKey<ClipPreviewPlayerState>();
    await tester.pumpApp(
      ClipPreviewPlayer(
        key: key,
        clip: clipA,
        showVideo: true,
        onInitialized: (_) {},
        onInitFailed: () {},
        controllerFactory: (_) => controller,
      ),
    );
    await tester.pump();
    await controller.play();
    expect(controller.value.isPlaying, isTrue);

    key.currentState?.pause();
    await tester.pump();

    expect(controller.value.isPlaying, isFalse);
  });
}
