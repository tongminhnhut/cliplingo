part of 'lesson_cubit.dart';

enum LessonStatus { initial, loading, success, failure }

final class LessonState extends Equatable {
  const LessonState({
    this.status = LessonStatus.initial,
    this.lesson,
    this.failure,
  });

  final LessonStatus status;

  /// Non-null only when [status] is [LessonStatus.success].
  final ClipLesson? lesson;

  /// Non-null only when [status] is [LessonStatus.failure].
  final Failure? failure;

  /// False for [MissingTranscriptFailure] (spec FR8): the UI then hides
  /// "Try again".
  bool get canRetry => failure != null && failure is! MissingTranscriptFailure;

  /// Success with at least one vocabulary entry.
  bool get hasVocabulary => lesson?.hasVocabulary ?? false;

  LessonState copyWith({
    LessonStatus? status,
    ClipLesson? Function()? lesson,
    Failure? Function()? failure,
  }) {
    return LessonState(
      status: status ?? this.status,
      lesson: lesson != null ? lesson() : this.lesson,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [status, lesson, failure];
}
