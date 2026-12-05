part of 'clip_import_cubit.dart';

enum ClipImportStatus { initial, picking, selected, failure, confirmed }

final class ClipImportState extends Equatable {
  const ClipImportState({
    this.status = ClipImportStatus.initial,
    this.clip,
    this.duration,
    this.failure,
  });

  final ClipImportStatus status;

  /// Currently selected clip. Kept on cancel and on pick failure.
  final ImportedClip? clip;

  /// Set by `previewLoaded` once the duration is within the limit.
  /// Null means not yet verified: the video stays hidden and confirm is
  /// disabled.
  final Duration? duration;

  /// Non-null only when [status] is [ClipImportStatus.failure].
  final Failure? failure;

  ClipImportState copyWith({
    ClipImportStatus? status,
    ImportedClip? Function()? clip,
    Duration? Function()? duration,
    Failure? Function()? failure,
  }) {
    return ClipImportState(
      status: status ?? this.status,
      clip: clip != null ? clip() : this.clip,
      duration: duration != null ? duration() : this.duration,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [status, clip, duration, failure];
}
