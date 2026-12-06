part of 'lesson_cubit.dart';

/// Phases of the study screen (TASK-004 spec FR2, FR6, FR8-FR10).
///
/// `initial -> transcribing -> noSpeech | transcriptionFailure | generating`
/// `generating -> ready | lessonFailure`
enum LessonStatus {
  initial,
  transcribing,
  noSpeech,
  transcriptionFailure,
  generating,
  ready,
  lessonFailure,
}

final class LessonState extends Equatable {
  const LessonState({
    this.status = LessonStatus.initial,
    this.lines = const [],
    this.vocabulary = const [],
    this.sceneTransform = '',
    this.activeIndex,
    this.failure,
    this.transcriptionStage,
    this.uploadPercent,
    this.videoPath,
    this.savedLessonId,
  });

  final LessonStatus status;
  final TranscriptionStage? transcriptionStage;
  final int? uploadPercent;
  final String? videoPath;
  final int? savedLessonId;

  /// Non-empty in [LessonStatus.generating] (hanzi-only),
  /// [LessonStatus.ready] and [LessonStatus.lessonFailure] (hanzi-only).
  final List<LessonLine> lines;

  /// Set only in [LessonStatus.ready]. May be empty.
  final List<VocabEntry> vocabulary;

  /// Set only in [LessonStatus.ready]. Empty string means the "reimagined
  /// scene" card is not shown (TASK-007 FR7, AC2, AC4).
  final String sceneTransform;

  /// Index into [lines] of the line being spoken, or null when none is
  /// active (spec A7).
  final int? activeIndex;

  /// Set in [LessonStatus.transcriptionFailure] and
  /// [LessonStatus.lessonFailure].
  final Failure? failure;

  bool get hasScript => lines.isNotEmpty;

  /// [LessonStatus.transcriptionFailure]: false for [ClipNotFoundFailure]
  /// (spec A9). [LessonStatus.lessonFailure]: true. Otherwise false.
  bool get canRetry => switch (status) {
    LessonStatus.transcriptionFailure =>
      failure != null &&
          failure is! ClipNotFoundFailure &&
          failure is! SavedLessonNotFoundFailure,
    LessonStatus.lessonFailure => true,
    LessonStatus.initial ||
    LessonStatus.transcribing ||
    LessonStatus.noSpeech ||
    LessonStatus.generating ||
    LessonStatus.ready => false,
  };

  LessonState copyWith({
    LessonStatus? status,
    TranscriptionStage? transcriptionStage,
    int? Function()? uploadPercent,
    int? savedLessonId,
    List<LessonLine>? lines,
    List<VocabEntry>? vocabulary,
    String? sceneTransform,
    int? Function()? activeIndex,
    Failure? Function()? failure,
  }) {
    final isTranscribing = (status ?? this.status) == LessonStatus.transcribing;
    return LessonState(
      transcriptionStage: isTranscribing
          ? transcriptionStage ?? this.transcriptionStage
          : null,
      uploadPercent: isTranscribing
          ? (uploadPercent != null ? uploadPercent() : this.uploadPercent)
          : null,
      videoPath: videoPath,
      savedLessonId: savedLessonId ?? this.savedLessonId,
      status: status ?? this.status,
      lines: lines ?? this.lines,
      vocabulary: vocabulary ?? this.vocabulary,
      sceneTransform: sceneTransform ?? this.sceneTransform,
      activeIndex: activeIndex != null ? activeIndex() : this.activeIndex,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    lines,
    vocabulary,
    sceneTransform,
    activeIndex,
    failure,
    transcriptionStage,
    uploadPercent,
    videoPath,
    savedLessonId,
  ];
}
