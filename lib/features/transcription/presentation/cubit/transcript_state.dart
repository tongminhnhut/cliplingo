part of 'transcript_cubit.dart';

enum TranscriptStatus { initial, loading, success, failure }

final class TranscriptState extends Equatable {
  const TranscriptState({
    this.status = TranscriptStatus.initial,
    this.transcript,
    this.failure,
  });

  final TranscriptStatus status;

  /// Non-null only when [status] is [TranscriptStatus.success].
  final Transcript? transcript;

  /// Non-null only when [status] is [TranscriptStatus.failure].
  final Failure? failure;

  /// Success with an empty (or missing) transcript, e.g. a silent clip.
  bool get isEmptyTranscript =>
      status == TranscriptStatus.success && (transcript?.isEmpty ?? true);

  TranscriptState copyWith({
    TranscriptStatus? status,
    Transcript? Function()? transcript,
    Failure? Function()? failure,
  }) {
    return TranscriptState(
      status: status ?? this.status,
      transcript: transcript != null ? transcript() : this.transcript,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [status, transcript, failure];
}
