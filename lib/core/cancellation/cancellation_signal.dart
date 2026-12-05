import 'dart:async';

/// A pure-Dart cancel handle. The presentation layer creates one per
/// request and passes it to a repository, which bridges it to its
/// transport (e.g. a Dio `CancelToken`). Cubits never import `dio`.
final class CancellationSignal {
  final Completer<void> _completer = Completer<void>();

  /// Whether [cancel] has been called.
  bool get isCancelled => _completer.isCompleted;

  /// Completes once, when [cancel] is first called.
  Future<void> get whenCancelled => _completer.future;

  /// Requests cancellation. Idempotent.
  void cancel() {
    if (!_completer.isCompleted) _completer.complete();
  }
}
