import 'package:cliplingo/core/error/failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Equatable value-equality for the failures that carry extra fields
  // (every other Failure has no fields, so default `props` equality is
  // already exercised through `failure_message_test.dart`'s identical
  // `const` literals).
  group('ValidationFailure', () {
    test('is equal when fieldErrors match', () {
      expect(
        const ValidationFailure({'email': 'invalid'}),
        const ValidationFailure({'email': 'invalid'}),
      );
    });

    test('is not equal when fieldErrors differ', () {
      expect(
        const ValidationFailure({'email': 'invalid'}),
        isNot(const ValidationFailure({'email': 'required'})),
      );
    });
  });

  group('ServerFailure', () {
    test('is equal when statusCode and code match', () {
      expect(
        const ServerFailure(statusCode: 500, code: 'server_error'),
        const ServerFailure(statusCode: 500, code: 'server_error'),
      );
    });

    test('is not equal when statusCode differs', () {
      expect(
        const ServerFailure(statusCode: 500),
        isNot(const ServerFailure(statusCode: 502)),
      );
    });

    test('is not equal when code differs', () {
      expect(
        const ServerFailure(code: 'a'),
        isNot(const ServerFailure(code: 'b')),
      );
    });
  });
}
