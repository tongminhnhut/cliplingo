import 'package:bloc_test/bloc_test.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/domain/entities/supported_clip_formats.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockClipImportRepository repository;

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
  const withinLimit = Duration(seconds: 90);

  setUp(() => repository = MockClipImportRepository());

  test('initial state is ClipImportState()', () {
    expect(ClipImportCubit(repository).state, const ClipImportState());
  });

  group('pickClip', () {
    blocTest<ClipImportCubit, ClipImportState>(
      'emits [picking, selected] with the new clip and no duration '
      'when the user picks a clip from the initial state',
      setUp: () => when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok<ImportedClip?>(clipA)),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const [
        ClipImportState(status: ClipImportStatus.picking),
        ClipImportState(status: ClipImportStatus.selected, clip: clipA),
      ],
      verify: (_) => verify(() => repository.pickClip()).called(1),
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'emits [picking, initial] when the user cancels with no clip selected',
      setUp: () => when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok<ImportedClip?>(null)),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const [
        ClipImportState(status: ClipImportStatus.picking),
        ClipImportState(),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'keeps the selected clip and its duration when the user cancels '
      'while a clip is already selected',
      setUp: () => when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok<ImportedClip?>(null)),
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.picking,
          clip: clipA,
          duration: withinLimit,
        ),
        ClipImportState(
          status: ClipImportStatus.selected,
          clip: clipA,
          duration: withinLimit,
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'replaces the clip and clears the duration when "Choose another" '
      'picks a new clip',
      setUp: () => when(
        () => repository.pickClip(),
      ).thenAnswer((_) async => const Ok<ImportedClip?>(clipB)),
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.picking,
          clip: clipA,
          duration: withinLimit,
        ),
        ClipImportState(status: ClipImportStatus.selected, clip: clipB),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'emits [picking, failure] and keeps the previous clip when the '
      'repository returns a failure',
      setUp: () => when(() => repository.pickClip()).thenAnswer(
        (_) async => const Err<ImportedClip?>(MediaPermissionDeniedFailure()),
      ),
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.picking,
          clip: clipA,
          duration: withinLimit,
        ),
        ClipImportState(
          status: ClipImportStatus.failure,
          clip: clipA,
          duration: withinLimit,
          failure: MediaPermissionDeniedFailure(),
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored while already picking',
      seed: () => const ClipImportState(status: ClipImportStatus.picking),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.pickClip(),
      expect: () => const <ClipImportState>[],
      verify: (_) => verifyNever(() => repository.pickClip()),
    );
  });

  group('previewLoaded', () {
    blocTest<ClipImportCubit, ClipImportState>(
      'sets the duration when it is within the limit',
      seed: () =>
          const ClipImportState(status: ClipImportStatus.selected, clip: clipA),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewLoaded(withinLimit),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.selected,
          clip: clipA,
          duration: withinLimit,
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'accepts a duration exactly at the limit (boundary)',
      seed: () =>
          const ClipImportState(status: ClipImportStatus.selected, clip: clipA),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewLoaded(maxClipDuration),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.selected,
          clip: clipA,
          duration: maxClipDuration,
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'fails with ClipExceedsLimitFailure and clears the clip when the '
      'duration is one millisecond over the limit (boundary)',
      seed: () =>
          const ClipImportState(status: ClipImportStatus.selected, clip: clipA),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewLoaded(
        maxClipDuration + const Duration(milliseconds: 1),
      ),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.failure,
          failure: ClipExceedsLimitFailure(),
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored when there is no selected clip',
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewLoaded(withinLimit),
      expect: () => const <ClipImportState>[],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored when status is not selected',
      seed: () => const ClipImportState(
        status: ClipImportStatus.confirmed,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewLoaded(withinLimit),
      expect: () => const <ClipImportState>[],
    );
  });

  group('previewFailed', () {
    blocTest<ClipImportCubit, ClipImportState>(
      'fails with UnplayableClipFailure and clears the clip and duration',
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.previewFailed(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.failure,
          failure: UnplayableClipFailure(),
        ),
      ],
    );
  });

  group('confirm', () {
    blocTest<ClipImportCubit, ClipImportState>(
      'moves to confirmed when a clip and its duration are set',
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.confirm(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.confirmed,
          clip: clipA,
          duration: withinLimit,
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored when the duration has not been verified yet',
      seed: () =>
          const ClipImportState(status: ClipImportStatus.selected, clip: clipA),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.confirm(),
      expect: () => const <ClipImportState>[],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored when there is no selected clip',
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.confirm(),
      expect: () => const <ClipImportState>[],
    );
  });

  group('confirmationHandled', () {
    blocTest<ClipImportCubit, ClipImportState>(
      'returns to selected after the next-step route has been handled',
      seed: () => const ClipImportState(
        status: ClipImportStatus.confirmed,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.confirmationHandled(),
      expect: () => const [
        ClipImportState(
          status: ClipImportStatus.selected,
          clip: clipA,
          duration: withinLimit,
        ),
      ],
    );

    blocTest<ClipImportCubit, ClipImportState>(
      'is ignored when not confirmed',
      seed: () => const ClipImportState(
        status: ClipImportStatus.selected,
        clip: clipA,
        duration: withinLimit,
      ),
      build: () => ClipImportCubit(repository),
      act: (cubit) => cubit.confirmationHandled(),
      expect: () => const <ClipImportState>[],
    );
  });
}
