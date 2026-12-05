import 'package:cliplingo/features/lesson/domain/entities/lesson_line.dart';

/// The index of the line being spoken at [position]: the largest `i` with
/// `lines[i].start <= position`, or `null` when [position] is before the
/// first line (or [lines] is empty). TASK-004 spec A7, FR5.
///
/// The line stays active through gaps and after its `end`.
///
/// Precondition: `lines[i].start` is non-decreasing (guaranteed by the
/// data layer, spec FR12). Must run in O(log n) (binary search, spec NFR2).
int? activeLineIndexAt(List<LessonLine> lines, Duration position) {
  if (lines.isEmpty) return null;

  var low = 0;
  var high = lines.length - 1;
  var result = -1;

  while (low <= high) {
    final mid = low + (high - low) ~/ 2;
    if (lines[mid].start <= position) {
      result = mid;
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }

  return result == -1 ? null : result;
}
