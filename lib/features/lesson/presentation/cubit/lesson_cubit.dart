import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:equatable/equatable.dart';

part 'lesson_state.dart';

class LessonCubit extends Cubit<LessonState> {
  LessonCubit({
    required LessonRepository repository,
    required String? transcript,
  }) : _repository = repository,
       _transcript = transcript,
       super(const LessonState());

  final LessonRepository _repository;
  final String? _transcript;

  CancellationSignal? _cancellation;

  /// Ignored while status == loading or status == success.
  /// transcript null/blank -> failure(MissingTranscriptFailure), no
  /// repository call.
  /// else loading (failure cleared) -> Ok(l): success(lesson: l)
  ///                               -> Err(f): failure(failure: f)
  Future<void> generate() async {
    if (state.status == LessonStatus.loading ||
        state.status == LessonStatus.success) {
      return;
    }

    final transcript = _transcript;
    if (transcript == null || transcript.trim().isEmpty) {
      emit(
        state.copyWith(
          status: LessonStatus.failure,
          failure: () => const MissingTranscriptFailure(),
        ),
      );
      return;
    }

    emit(state.copyWith(status: LessonStatus.loading, failure: () => null));

    final cancellation = CancellationSignal();
    _cancellation = cancellation;

    final result = await _repository.generateLesson(
      transcript,
      cancellation: cancellation,
    );
    if (isClosed) return;

    switch (result) {
      case Ok(value: final lesson):
        emit(
          state.copyWith(
            status: LessonStatus.success,
            lesson: () => lesson,
            failure: () => null,
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(status: LessonStatus.failure, failure: () => failure),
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
