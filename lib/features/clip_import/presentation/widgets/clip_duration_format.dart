/// Formats a [Duration] for display as `m:ss` (or `h:mm:ss` for an hour or
/// more). Clips are capped at 3 minutes, so the short form covers every
/// expected value; the long form is only a defensive fallback.
String formatClipDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  final paddedSeconds = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final paddedMinutes = minutes.toString().padLeft(2, '0');
    return '$hours:$paddedMinutes:$paddedSeconds';
  }
  return '$minutes:$paddedSeconds';
}
