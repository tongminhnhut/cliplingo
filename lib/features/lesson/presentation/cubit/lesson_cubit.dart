import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/active_line.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_source.dart';
import 'package:cliplingo/features/lesson/domain/entities/saved_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/saved_lesson_repository.dart';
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
    required SavedLessonRepository savedLessonRepository,
    required LessonSource source,
  }) : _transcriptionRepository = transcriptionRepository,
       _lessonRepository = lessonRepository,
       _savedLessons = savedLessonRepository,
       _source = source,
       super(
         LessonState(
           videoPath: source is ImportedClipSource ? source.clipPath : null,
         ),
       );

  final TranscriptionRepository _transcriptionRepository;
  final LessonRepository _lessonRepository;
  final SavedLessonRepository _savedLessons;
  final LessonSource _source;
  String? _fingerprint;
  bool _loading = false;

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

  /// Resolves a saved lesson or checks the picked clip before going online.
  Future<void> load() async {
    if (isClosed || _loading || state.status != LessonStatus.initial) return;
    _loading = true;
    switch (_source) {
      case SavedLessonSource(:final lessonId):
        final result = await _savedLessons.findById(lessonId);
        if (isClosed) return;
        if (result case Ok(value: final saved?)) {
          _showSaved(saved, videoPath: saved.videoPath);
        } else {
          _fail(const SavedLessonNotFoundFailure());
        }
      case ImportedClipSource(:final clipPath):
        if (clipPath == null || clipPath.trim().isEmpty) {
          _fail(const ClipNotFoundFailure());
          return;
        }
        final fingerprint = await _savedLessons.fingerprintOf(clipPath);
        if (isClosed) return;
        if (fingerprint case Ok(value: final key)) {
          _fingerprint = key;
          final result = await _savedLessons.findByFingerprint(key);
          if (isClosed) return;
          if (result case Ok(value: final saved?)) {
            _showSaved(saved, videoPath: clipPath);
            return;
          }
        }
        await _runPipeline(clipPath);
    }
  }

  void _fail(Failure failure) => emit(
    state.copyWith(
      status: LessonStatus.transcriptionFailure,
      failure: () => failure,
    ),
  );

  void _showSaved(SavedLesson saved, {required String? videoPath}) {
    emit(
      LessonState(
        status: LessonStatus.ready,
        videoPath: videoPath,
        savedLessonId: saved.id,
        lines: saved.lesson.lines,
        vocabulary: saved.lesson.vocabulary,
        sceneTransform: saved.sceneTransform ?? '',
        activeIndex: activeLineIndexAt(saved.lesson.lines, _lastPosition),
      ),
    );
  }

  /// transcriptionFailure with `canRetry` -> full pipeline again (lines
  /// cleared). lessonFailure -> lesson call only, from the kept segments
  /// (no upload). Otherwise ignored (spec FR9, FR10, FR15, A9).
  Future<void> retry() async {
    if (isClosed) return;
    switch (state.status) {
      case LessonStatus.transcriptionFailure:
        if (!state.canRetry) return;
        final clipPath = state.videoPath;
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
    if (isClosed || state.lines.isEmpty) return;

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
        transcriptionStage: TranscriptionStage.preparingAudio,
        lines: const [],
        vocabulary: const [],
        sceneTransform: '',
        activeIndex: () => null,
        failure: () => null,
      ),
    );

    final cancellation = CancellationSignal();
    _cancellation = cancellation;

    final result = await _transcriptionRepository.transcribe(
      clipPath,
      cancellation: cancellation,
      onProgress: _progressChanged,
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

  void _progressChanged(TranscriptionProgress progress) {
    if (isClosed || state.status != LessonStatus.transcribing) return;
    final fraction = progress.fraction;
    final percent =
        progress.stage == TranscriptionStage.uploading &&
            fraction != null &&
            fraction.isFinite
        ? (fraction.clamp(0.0, 1.0) * 100).floor()
        : null;
    if (progress.stage == state.transcriptionStage &&
        (percent == state.uploadPercent ||
            (percent != null && percent < (state.uploadPercent ?? 0)))) {
      return;
    }
    emit(
      state.copyWith(
        transcriptionStage: progress.stage,
        uploadPercent: () => percent,
      ),
    );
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
            sceneTransform: lesson.sceneTransform,
            activeIndex: () => activeIndex,
            failure: () => null,
          ),
        );
        final fingerprint = _fingerprint;
        if (_source case ImportedClipSource(
          :final clipPath?,
          :final displayName,
        ) when fingerprint != null) {
          unawaited(_save(clipPath, fingerprint, displayName, lesson));
        }
      case Err(:final failure):
        emit(
          state.copyWith(
            status: LessonStatus.lessonFailure,
            failure: () => failure,
          ),
        );
    }
  }

  Future<void> _save(
    String path,
    String fingerprint,
    String displayName,
    ClipLesson lesson,
  ) async {
    final result = await _savedLessons.save(
      sourceClipPath: path,
      fingerprint: fingerprint,
      displayName: displayName,
      lesson: lesson,
    );
    if (isClosed) return;
    if (result case Ok(value: final saved)) {
      emit(state.copyWith(savedLessonId: saved.id));
    }
  }

  /// Cancels the in-flight `CancellationSignal`, then closes.
  @override
  Future<void> close() {
    _cancellation?.cancel();
    return super.close();
  }
}
