import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/active_line.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/transcription_repository.dart';
import 'package:equatable/equatable.dart';

part 'lesson_state.dart';

/// The study screen's only Cubit (TASK-004 spec NFR1). Runs the
/// transcribe -> generate pipeline (spec A2, A3) and tracks the active
/// script line from positions reported by the widget layer.
///
/// No Flutter, `dio` or `video_player` imports.
class LessonCubit extends Cubit<LessonState> {
  LessonCubit({
    required TranscriptionRepository transcriptionRepository,
    required LessonRepository lessonRepository,
    required String? clipPath,
  }) : _transcriptionRepository = transcriptionRepository,
       _lessonRepository = lessonRepository,
       _clipPath = clipPath,
       super(const LessonState());

  final TranscriptionRepository _transcriptionRepository;
  final LessonRepository _lessonRepository;
  final String? _clipPath;

  /// The signal of the call in flight (transcription or lesson). A new one
  /// is created per call.
  CancellationSignal? _cancellation;

  /// The cleaned segments from the last successful transcription, kept so a
  /// lesson-only retry (spec FR10, A9) does not re-upload the clip.
  List<TranscriptSegment>? _segments;

  /// The last position reported by the widget layer (spec R10), used to
  /// seed `activeIndex` as soon as lines appear, even if `positionChanged`
  /// was called before the script existed.
  Duration _lastPosition = Duration.zero;

  /// Runs the pipeline. Only from [LessonStatus.initial] (spec FR15).
  ///
  /// `clipPath` null/blank -> transcriptionFailure(ClipNotFoundFailure), no
  /// call. Else transcribing -> noSpeech | transcriptionFailure |
  /// generating (hanzi-only lines, activeIndex from the last position) ->
  /// ready (activeIndex kept) | lessonFailure (lines and activeIndex kept).
  Future<void> load() async {
    if (state.status != LessonStatus.initial) return;

    final clipPath = _clipPath;
    if (clipPath == null || clipPath.trim().isEmpty) {
      emit(
        state.copyWith(
          status: LessonStatus.transcriptionFailure,
          failure: () => const ClipNotFoundFailure(),
        ),
      );
      return;
    }

    await _runPipeline(clipPath);
  }

  /// transcriptionFailure with `canRetry` -> full pipeline again (lines
  /// cleared). lessonFailure -> lesson call only, from the kept segments
  /// (no upload). Otherwise ignored (spec FR9, FR10, FR15, A9).
  Future<void> retry() async {
    switch (state.status) {
      case LessonStatus.transcriptionFailure:
        if (!state.canRetry) return;
        final clipPath = _clipPath;
        if (clipPath == null || clipPath.trim().isEmpty) return;
        await _runPipeline(clipPath);
      case LessonStatus.lessonFailure:
        final segments = _segments;
        if (segments == null || segments.isEmpty) return;
        emit(
          state.copyWith(status: LessonStatus.generating, failure: () => null),
        );
        await _runLesson(segments);
      case LessonStatus.initial:
      case LessonStatus.transcribing:
      case LessonStatus.noSpeech:
      case LessonStatus.generating:
      case LessonStatus.ready:
        return;
    }
  }

  /// Called by the widget layer on every player position update. Stores
  /// the position and emits only when the active index changes (spec FR5,
  /// NFR2, AC8).
  void positionChanged(Duration position) {
    _lastPosition = position;
    if (state.lines.isEmpty) return;

    final index = activeLineIndexAt(state.lines, position);
    if (index == state.activeIndex) return;

    emit(state.copyWith(activeIndex: () => index));
  }

  /// Transcribes [clipPath], then (if speech is found) runs the lesson call
  /// (spec FR2, A2). Emits `transcribing`, then `noSpeech` |
  /// `transcriptionFailure` | `generating` (hanzi-only lines, seeded from
  /// `_lastPosition`).
  Future<void> _runPipeline(String clipPath) async {
    emit(
      state.copyWith(
        status: LessonStatus.transcribing,
        lines: const [],
        vocabulary: const [],
        activeIndex: () => null,
        failure: () => null,
      ),
    );

    final cancellation = CancellationSignal();
    _cancellation = cancellation;

    final result = await _transcriptionRepository.transcribe(
      clipPath,
      cancellation: cancellation,
    );
    if (isClosed) return;

    switch (result) {
      case Err(:final failure):
        emit(
          state.copyWith(
            status: LessonStatus.transcriptionFailure,
            failure: () => failure,
          ),
        );
      case Ok(value: final transcript) when transcript.segments.isEmpty:
        emit(state.copyWith(status: LessonStatus.noSpeech));
      case Ok(value: final transcript):
        _segments = transcript.segments;
        final lines = [
          for (final segment in transcript.segments)
            LessonLine.fromSegment(segment),
        ];
        final activeIndex = activeLineIndexAt(lines, _lastPosition);
        emit(
          state.copyWith(
            status: LessonStatus.generating,
            lines: lines,
            activeIndex: () => activeIndex,
          ),
        );
        await _runLesson(transcript.segments);
    }
  }

  /// Generates pinyin, translation and vocabulary for [segments] (no
  /// upload) and emits `ready` | `lessonFailure` (spec FR10, FR11).
  /// Assumes the caller already emitted `generating`.
  Future<void> _runLesson(List<TranscriptSegment> segments) async {
    final cancellation = CancellationSignal();
    _cancellation = cancellation;

    final result = await _lessonRepository.generateLesson(
      segments,
      cancellation: cancellation,
    );
    if (isClosed) return;

    switch (result) {
      case Ok(value: final lesson):
        final activeIndex = activeLineIndexAt(lesson.lines, _lastPosition);
        emit(
          state.copyWith(
            status: LessonStatus.ready,
            lines: lesson.lines,
            vocabulary: lesson.vocabulary,
            activeIndex: () => activeIndex,
            failure: () => null,
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(
            status: LessonStatus.lessonFailure,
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
