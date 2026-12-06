import 'package:video_player/video_player.dart';

/// Seek step shared by `SeekButtons` and `DoubleTapSeekLayer` on both
/// players (FR12-FR14, plan item #4).
const Duration kSeekStep = Duration(seconds: 10);

/// Clamps `position + delta` to `[0, duration]` (FR14, AC20). Pure function
/// so it can be unit-tested without a `VideoPlayerController` (NFR7).
Duration clampSeekTarget({
  required Duration position,
  required Duration delta,
  required Duration duration,
}) {
  final target = position + delta;
  if (target <= Duration.zero) return Duration.zero;
  if (target >= duration) return duration;
  return target;
}

/// Tracks the last *requested* (not yet reflected in `value.position`) seek
/// target per controller, so a second rapid seek compounds onto it instead
/// of reading `value.position`, which `video_player` only updates once the
/// platform seek completes (review.md round 1, m2).
final _pendingSeekTarget = Expando<Duration>();

/// Seeks [controller] by [delta] from its *latest* position — the pending
/// target of an in-flight seek, if there is one, otherwise `value.position`
/// — so repeated seeks in a row compound (AC22), clamped to `[0, duration]`.
///
/// A no-op when the controller is not initialized (AC23). `seekTo` alone
/// does not change play/pause, so the current state is kept (FR14).
Future<void> seekBy(VideoPlayerController controller, Duration delta) async {
  final value = controller.value;
  if (!value.isInitialized) return;
  final base = _pendingSeekTarget[controller] ?? value.position;
  final target = clampSeekTarget(
    position: base,
    delta: delta,
    duration: value.duration,
  );
  _pendingSeekTarget[controller] = target;
  try {
    await controller.seekTo(target);
  } finally {
    // Only clear it if no later call has already overwritten it with a
    // newer target while this seek was in flight.
    if (_pendingSeekTarget[controller] == target) {
      _pendingSeekTarget[controller] = null;
    }
  }
}
