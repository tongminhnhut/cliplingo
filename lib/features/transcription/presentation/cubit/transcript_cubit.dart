import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/transcription/domain/entities/transcript.dart';
import 'package:cliplingo/features/transcription/domain/repositories/transcription_repository.dart';
import 'package:equatable/equatable.dart';

part 'transcript_state.dart';

class TranscriptCubit extends Cubit<TranscriptState> {
  TranscriptCubit({
    required TranscriptionRepository repository,
    required String? clipPath,
  }) : _repository = repository,
       _clipPath = clipPath,
       super(const TranscriptState());

  final TranscriptionRepository _repository;
  final String? _clipPath;

  CancellationSignal? _cancellation;

  /// Ignored while status == loading or status == success.
  /// clipPath null/blank -> failure(ClipNotFoundFailure), no repository call.
  /// else loading (failure cleared) -> Ok(t): success(transcript: t)
  ///                               -> Err(f): failure(failure: f)
  Future<void> transcribe() async {
    if (state.status == TranscriptStatus.loading ||
        state.status == TranscriptStatus.success) {
      return;
    }

    final clipPath = _clipPath;
    if (clipPath == null || clipPath.trim().isEmpty) {
      emit(
        state.copyWith(
          status: TranscriptStatus.failure,
          failure: () => const ClipNotFoundFailure(),
        ),
      );
      return;
    }

    emit(state.copyWith(status: TranscriptStatus.loading, failure: () => null));

    final cancellation = CancellationSignal();
    _cancellation = cancellation;

    final result = await _repository.transcribe(
      clipPath,
      cancellation: cancellation,
    );
    if (isClosed) return;

    switch (result) {
      case Ok(value: final transcript):
        emit(
          state.copyWith(
            status: TranscriptStatus.success,
            transcript: () => transcript,
            failure: () => null,
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(
            status: TranscriptStatus.failure,
            failure: () => failure,
          ),
        );
    }
  }

  /// Cancels the in-flight `CancellationSignal`, then closes.
  @override
  Future<void> close() {
    _cancellation?.cancel();
    return super.close();
  }
}
