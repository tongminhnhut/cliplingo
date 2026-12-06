import 'dart:async';
import 'dart:io';

import 'package:cliplingo/core/cancellation/cancellation_signal.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/log_redirection_strategy.dart';
import 'package:ffmpeg_kit_flutter_new_audio/media_information_session.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:ffmpeg_kit_flutter_new_audio/session.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart' as p;

sealed class AudioExtractionResult {
  const AudioExtractionResult();
}

final class AudioExtracted extends AudioExtractionResult {
  const AudioExtracted(this.path);
  final String path;
}

final class NoAudioTrack extends AudioExtractionResult {
  const NoAudioTrack();
}

final class ExtractionFailed extends AudioExtractionResult {
  const ExtractionFailed();
}

/// The caller owns the per-request directory, including partial outputs.
class AudioExtractor {
  AudioExtractor({Logger? logger}) : _logger = logger ?? Logger();

  final Logger _logger;

  Future<AudioExtractionResult> extract(
    String clipPath,
    Directory directory, {
    CancellationSignal? cancellation,
  }) async {
    final job = _ExtractionJob(cancellation);
    try {
      FFmpegKitConfig.setLogRedirectionStrategy(
        LogRedirectionStrategy.neverPrintLogs,
      );
      await FFmpegKitConfig.disableLogs();
      await FFmpegKitConfig.disableStatistics();
      if (job.cancelled) return const ExtractionFailed();
      final probeDone = Completer<MediaInformationSession>();
      final probe = await FFprobeKit.getMediaInformationAsync(
        clipPath,
        probeDone.complete,
      );
      final finished = await job.wait(probe, probeDone.future);
      final info = finished.getMediaInformation();
      if (job.cancelled ||
          !ReturnCode.isSuccess(await finished.getReturnCode()) ||
          info == null) {
        return const ExtractionFailed();
      }
      final stream = info
          .getStreams()
          .where((s) => s.getType() == 'audio')
          .firstOrNull;
      if (stream == null) return const NoAudioTrack();
      final extension = switch (stream.getCodec()) {
        'aac' => 'm4a',
        'opus' || 'vorbis' => 'webm',
        'mp3' => 'mp3',
        _ => null,
      };
      final input = [
        '-nostdin',
        '-hide_banner',
        '-loglevel',
        'quiet',
        '-y',
        '-i',
        clipPath,
        '-vn',
        '-map',
        '0:a:0',
      ];
      if (extension != null) {
        final path = p.join(directory.path, 'copy.$extension');
        if (await job.encode([...input, '-c:a', 'copy', path])) {
          return AudioExtracted(path);
        }
      }
      final path = p.join(directory.path, 'encoded.m4a');
      final success = await job.encode([
        ...input,
        '-c:a',
        'aac',
        '-b:a',
        '64k',
        '-ac',
        '1',
        '-ar',
        '16000',
        path,
      ]);
      return success ? AudioExtracted(path) : const ExtractionFailed();
    } on Object catch (error, stackTrace) {
      // Never log the clip path or any extracted content (NFR6) — only the
      // error type/stack trace, so a silent fallback is at least visible in
      // debug logs (see docs/tasks/TASK-006/review.md Round 1, MAJOR finding).
      _logger.w(
        'Audio extraction unavailable: ${error.runtimeType}',
        stackTrace: stackTrace,
      );
      return const ExtractionFailed();
    }
  }
}

/// Only cancel the native session belonging to this import. A cancellation
/// during native session creation is handled as soon as its ID is available.
class _ExtractionJob {
  _ExtractionJob(this.signal) {
    unawaited(signal?.whenCancelled.then((_) => _cancelSession()));
  }
  final CancellationSignal? signal;
  int? _sessionId;
  bool get cancelled => signal?.isCancelled ?? false;

  Future<void> _cancelSession() async {
    final id = _sessionId;
    if (id == null) return;
    try {
      await FFmpegKit.cancel(id);
    } on Object {
      // The session may already have completed.
    }
  }

  Future<T> wait<T extends Session>(T session, Future<T> completion) async {
    _sessionId = session.getSessionId();
    try {
      if (cancelled) await _cancelSession();
      return await completion;
    } finally {
      _sessionId = null;
    }
  }

  Future<bool> encode(List<String> arguments) async {
    if (cancelled) return false;
    final completed = Completer<FFmpegSession>();
    final session = await FFmpegKit.executeWithArgumentsAsync(
      arguments,
      completed.complete,
    );
    final result = await wait(session, completed.future);
    return !cancelled && ReturnCode.isSuccess(await result.getReturnCode());
  }
}
