import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/failure_message.dart';
import 'package:cliplingo/l10n/gen/app_localizations_en.dart';
import 'package:cliplingo/l10n/gen/app_localizations_vi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Every [Failure] subclass must map to a non-empty, localized string in
  // both supported locales (NFR4, AC14, AC8-AC11, AC15, AC16).
  final failures = <Failure>[
    const NetworkFailure(),
    const TimeoutFailure(),
    const UnauthorizedFailure(),
    const ForbiddenFailure(),
    const NotFoundFailure(),
    const ValidationFailure({'email': 'invalid'}),
    const ServerFailure(statusCode: 500, code: 'server_error'),
    const MediaPermissionDeniedFailure(),
    const UnsupportedClipFailure(),
    const UnreadableClipFailure(),
    const UnplayableClipFailure(),
    const ClipExceedsLimitFailure(),
    const UnknownFailure(),
  ];

  for (final locale in [
    AppLocalizationsEn(),
    AppLocalizationsVi(),
  ]) {
    group('toMessage (${locale.localeName})', () {
      for (final failure in failures) {
        test('${failure.runtimeType} maps to a non-empty message', () {
          final message = failure.toMessage(locale);

          expect(message, isNotEmpty);
        });
      }

      test('ServerFailure and UnknownFailure share the generic message', () {
        expect(
          const ServerFailure().toMessage(locale),
          const UnknownFailure().toMessage(locale),
        );
      });
    });
  }

  test('toMessage never returns the same text for every failure', () {
    final l10n = AppLocalizationsEn();
    final messages = failures.map((f) => f.toMessage(l10n)).toSet();

    // ServerFailure and UnknownFailure legitimately collapse to the same
    // generic message (see failure_message.dart), so we expect one fewer
    // distinct message than failures.
    expect(messages.length, failures.length - 1);
  });
}
