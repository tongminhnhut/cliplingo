import 'dart:io';

import 'package:cliplingo/core/database/app_database.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/data/datasources/clip_file_store.dart';
import 'package:cliplingo/features/lesson/data/datasources/clip_fingerprinter.dart';
import 'package:cliplingo/features/lesson/data/models/saved_lesson_mapper.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/saved_lesson.dart';
import 'package:cliplingo/features/lesson/domain/repositories/saved_lesson_repository.dart';
import 'package:drift/drift.dart';
import 'package:logger/logger.dart';

class SavedLessonRepositoryImpl implements SavedLessonRepository {
  SavedLessonRepositoryImpl(
    this._db,
    this._fingerprinter,
    this._files, {
    Logger? logger,
  }) : _logger = logger ?? Logger();

  final AppDatabase _db;
  final ClipFingerprinter _fingerprinter;
  final ClipFileStore _files;
  final Logger _logger;
  final _pending = <String, Future<Result<SavedLesson>>>{};

  @override
  Future<Result<String>> fingerprintOf(String clipPath) async {
    try {
      return Ok(await _fingerprinter.fingerprint(clipPath));
    } on PathNotFoundException {
      return const Err(ClipNotFoundFailure());
    } on Object {
      return const Err(LocalStorageFailure());
    }
  }

  @override
  Future<Result<SavedLesson?>> findById(int id) => _find(
    _db.select(_db.savedClips)..where((row) => row.id.equals(id)),
  );

  @override
  Future<Result<SavedLesson?>> findByFingerprint(String fingerprint) => _find(
    _byFingerprint(fingerprint),
  );

  SimpleSelectStatement<$SavedClipsTable, SavedClip> _byFingerprint(
    String fingerprint,
  ) =>
      _db.select(_db.savedClips)
        ..where((row) => row.fingerprint.equals(fingerprint));

  Future<Result<SavedLesson?>> _find(
    SimpleSelectStatement<$SavedClipsTable, SavedClip> query,
  ) async {
    try {
      final clip = await query.getSingleOrNull();
      return Ok(clip == null ? null : await _load(clip));
    } on Object {
      return const Err(LocalStorageFailure());
    }
  }

  Future<SavedLesson> _load(SavedClip clip) async {
    final lines =
        await (_db.select(_db.lessonLines)
              ..where((row) => row.clipId.equals(clip.id))
              ..orderBy([(row) => OrderingTerm.asc(row.lineIndex)]))
            .get();
    final words =
        await (_db.select(_db.vocabEntries)
              ..where((row) => row.clipId.equals(clip.id))
              ..orderBy([(row) => OrderingTerm.asc(row.position)]))
            .get();
    return SavedLesson(
      id: clip.id,
      fingerprint: clip.fingerprint,
      displayName: clip.displayName,
      videoPath: await _files.resolve(clip.videoFile),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        clip.createdAt,
        isUtc: true,
      ),
      lesson: ClipLesson(
        lines: lines.map((line) => line.toDomain()).toList(),
        vocabulary: words.map((word) => word.toDomain()).toList(),
        sceneTransform: clip.sceneTransform ?? '',
      ),
      sceneTransform: clip.sceneTransform,
    );
  }

  @override
  Future<Result<SavedLesson>> save({
    required String sourceClipPath,
    required String fingerprint,
    required String displayName,
    required ClipLesson lesson,
  }) => _pending.putIfAbsent(
    fingerprint,
    () =>
        _save(
          sourceClipPath,
          fingerprint,
          displayName,
          lesson,
        ).whenComplete(() {
          final _ = _pending.remove(fingerprint);
        }),
  );

  Future<Result<SavedLesson>> _save(
    String sourceClipPath,
    String fingerprint,
    String displayName,
    ClipLesson lesson,
  ) async {
    String? copied;
    try {
      final existing = await _byFingerprint(fingerprint).getSingleOrNull();
      if (existing != null) return Ok(await _load(existing));
      final relative = await _files.copyIn(sourceClipPath, fingerprint);
      copied = relative;
      final videoPath = await _files.resolve(relative);
      if (videoPath == null) throw const FileSystemException();
      final size = await File(videoPath).length();
      final now = DateTime.now().toUtc();
      final id = await _db.transaction(() async {
        final id = await _db
            .into(_db.savedClips)
            .insert(
              SavedClipsCompanion.insert(
                fingerprint: fingerprint,
                displayName: displayName,
                videoFile: relative,
                sizeBytes: size,
                createdAt: now.millisecondsSinceEpoch,
                // Blank caption is stored as NULL, same as "absent" (FR5,
                // FR7): the UI treats both identically.
                sceneTransform: lesson.hasSceneTransform
                    ? Value(lesson.sceneTransform)
                    : const Value.absent(),
              ),
            );
        await _db.batch((batch) {
          batch
            ..insertAll(_db.lessonLines, [
              for (final line in lesson.lines)
                LessonLinesCompanion.insert(
                  clipId: id,
                  lineIndex: line.index,
                  startMs: line.start.inMilliseconds,
                  endMs: line.end.inMilliseconds,
                  hanzi: line.hanzi,
                  pinyin: line.pinyin,
                  translation: line.translation,
                ),
            ])
            ..insertAll(_db.vocabEntries, [
              for (final (position, word) in lesson.vocabulary.indexed)
                VocabEntriesCompanion.insert(
                  clipId: id,
                  position: position,
                  word: word.word,
                  pinyin: word.pinyin,
                  meaning: word.meaning,
                ),
            ]);
        });
        return id;
      });
      return Ok(
        SavedLesson(
          id: id,
          fingerprint: fingerprint,
          displayName: displayName,
          videoPath: videoPath,
          lesson: lesson,
          createdAt: now,
          sceneTransform: lesson.hasSceneTransform
              ? lesson.sceneTransform
              : null,
        ),
      );
    } on Object {
      _logger.w('Could not save lesson locally.');
      if (copied != null) {
        try {
          await _files.delete(copied);
        } on Object {
          _logger.w('Could not clean up a failed lesson save.');
        }
      }
      return const Err(LocalStorageFailure());
    }
  }
}
