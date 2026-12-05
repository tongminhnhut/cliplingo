import 'package:cliplingo/features/clip_import/presentation/widgets/clip_duration_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatClipDuration', () {
    test('formats zero as 0:00', () {
      expect(formatClipDuration(Duration.zero), '0:00');
    });

    test('pads single-digit seconds', () {
      expect(formatClipDuration(const Duration(seconds: 5)), '0:05');
    });

    test('formats minutes and seconds without padding minutes', () {
      expect(
        formatClipDuration(const Duration(minutes: 1, seconds: 30)),
        '1:30',
      );
    });

    test('formats exactly the 3-minute clip limit', () {
      expect(formatClipDuration(const Duration(minutes: 3)), '3:00');
    });

    test('falls back to h:mm:ss for an hour or more (defensive branch, '
        'unreachable in production once clips are capped at 3 minutes)', () {
      expect(
        formatClipDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });

    test('pads minutes in the h:mm:ss form', () {
      expect(
        formatClipDuration(const Duration(hours: 2, seconds: 9)),
        '2:00:09',
      );
    });
  });
}
