import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/clip_import/data/models/picked_video_file.dart';
import 'package:cliplingo/features/clip_import/data/repositories/clip_import_repository_impl.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/domain/entities/supported_clip_formats.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockClipPickerSource source;
  late ClipImportRepositoryImpl repository;

  setUp(() {
    source = MockClipPickerSource();
    repository = ClipImportRepositoryImpl(source);
  });

  // `Result`, `Ok` and `Err` are not `Equatable`, so never compare a
  // `Result` with `==` (two `Err`/`Ok` instances are only `==` by
  // incidental `const` canonicalization). Match on the runtime type via
  // `isA<T>()` and assert on the unwrapped `value`/`failure` instead, per
  // `unit-testing/examples.md`.
  ImportedClip? okValue(Result<ImportedClip?> result) {
    expect(result, isA<Ok<ImportedClip?>>());
    return (result as Ok<ImportedClip?>).value;
  }

  group('pickClip', () {
    test('returns Ok(null) when the user cancels the picker', () async {
      when(() => source.pickVideo()).thenAnswer((_) async => null);

      final result = await repository.pickClip();

      expect(okValue(result), isNull);
    });

    test('returns Ok(clip) for a valid, supported, in-limit video', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.mp4',
          name: 'clip.mp4',
          size: 1024,
          extension: 'mp4',
        ),
      );

      final result = await repository.pickClip();

      expect(
        okValue(result),
        const ImportedClip(
          path: '/cache/clip.mp4',
          name: 'clip.mp4',
          sizeBytes: 1024,
          extension: 'mp4',
        ),
      );
    });

    test('lower-cases a mixed-case extension reported by the picker', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.MOV',
          name: 'clip.MOV',
          size: 1024,
          extension: 'MOV',
        ),
      );

      final result = await repository.pickClip();

      expect(
        okValue(result),
        const ImportedClip(
          path: '/cache/clip.MOV',
          name: 'clip.MOV',
          sizeBytes: 1024,
          extension: 'mov',
        ),
      );
    });

    test('falls back to parsing the extension from the name when the '
        'picker reports none', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.m4v',
          name: 'clip.m4v',
          size: 1024,
        ),
      );

      final result = await repository.pickClip();

      expect(
        okValue(result),
        const ImportedClip(
          path: '/cache/clip.m4v',
          name: 'clip.m4v',
          sizeBytes: 1024,
          extension: 'm4v',
        ),
      );
    });

    test('returns Err(UnreadableClipFailure) when the path is null', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: null,
          name: 'clip.mp4',
          size: 1024,
          extension: 'mp4',
        ),
      );

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnreadableClipFailure(),
        ),
      );
    });

    test('returns Err(UnreadableClipFailure) when the file is empty', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.mp4',
          name: 'clip.mp4',
          size: 0,
          extension: 'mp4',
        ),
      );

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnreadableClipFailure(),
        ),
      );
    });

    test('returns Err(UnsupportedClipFailure) when the extension is not '
        'supported', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.mkv',
          name: 'clip.mkv',
          size: 1024,
          extension: 'mkv',
        ),
      );

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnsupportedClipFailure(),
        ),
      );
    });

    test('returns Err(UnsupportedClipFailure) when neither the picker nor '
        'the name carries an extension', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip',
          name: 'clip',
          size: 1024,
        ),
      );

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnsupportedClipFailure(),
        ),
      );
    });

    test('accepts a clip exactly at the size limit (boundary)', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.mp4',
          name: 'clip.mp4',
          size: maxClipSizeBytes,
          extension: 'mp4',
        ),
      );

      final result = await repository.pickClip();

      expect(result, isA<Ok<ImportedClip?>>());
    });

    test('returns Err(ClipExceedsLimitFailure) one byte over the size '
        'limit (boundary)', () async {
      when(() => source.pickVideo()).thenAnswer(
        (_) async => const PickedVideoFile(
          path: '/cache/clip.mp4',
          name: 'clip.mp4',
          size: maxClipSizeBytes + 1,
          extension: 'mp4',
        ),
      );

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const ClipExceedsLimitFailure(),
        ),
      );
    });

    for (final code in [
      'read_external_storage_denied',
      'photo_access_denied',
      'camera_access_denied',
    ]) {
      test(
        'maps PlatformException("$code") to MediaPermissionDeniedFailure',
        () async {
          when(
            () => source.pickVideo(),
          ).thenThrow(PlatformException(code: code));

          final result = await repository.pickClip();

          expect(
            result,
            isA<Err<ImportedClip?>>().having(
              (e) => e.failure,
              'failure',
              const MediaPermissionDeniedFailure(),
            ),
          );
        },
      );
    }

    test('maps an unrelated PlatformException to UnknownFailure', () async {
      when(
        () => source.pickVideo(),
      ).thenThrow(PlatformException(code: 'unavailable'));

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnknownFailure(),
        ),
      );
    });

    test('maps an unexpected exception to UnknownFailure', () async {
      when(() => source.pickVideo()).thenThrow(Exception('boom'));

      final result = await repository.pickClip();

      expect(
        result,
        isA<Err<ImportedClip?>>().having(
          (e) => e.failure,
          'failure',
          const UnknownFailure(),
        ),
      );
    });
  });
}
