import 'dart:async';

import 'package:cliplingo/core/database/app_database.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:cliplingo/features/home/domain/repositories/lesson_history_repository.dart';
import 'package:drift/drift.dart';
import 'package:logger/logger.dart';

class LessonHistoryRepositoryImpl implements LessonHistoryRepository {
  LessonHistoryRepositoryImpl(this._db, {Logger? logger})
    : _logger = logger ?? Logger();

  final AppDatabase _db;
  final Logger _logger;

  @override
  Stream<Result<List<LearnedWordsDay>>> watchByDay() {
    final clips = _db.savedClips;
    final words = _db.vocabEntries;
    final query =
        _db.select(clips).join([
          leftOuterJoin(words, words.clipId.equalsExp(clips.id)),
        ])..orderBy([
          OrderingTerm.desc(clips.createdAt),
          OrderingTerm.desc(clips.id),
          OrderingTerm.asc(words.position),
        ]);
    return query
        .watch()
        .map(_groupByDay)
        .transform(
          StreamTransformer.fromHandlers(
            handleData: (days, sink) => sink.add(Ok(days)),
            handleError: (error, stack, sink) {
              _logger.w('Could not load lesson history.');
              sink.add(const Err(LocalStorageFailure()));
            },
          ),
        );
  }

  List<LearnedWordsDay> _groupByDay(List<TypedResult> rows) {
    final byClip = <SavedClip, List<LearnedWord>>{};
    for (final row in rows) {
      final clip = row.readTable(_db.savedClips);
      final words = byClip.putIfAbsent(clip, () => []);
      final word = row.readTableOrNull(_db.vocabEntries);
      if (word != null) {
        words.add(
          LearnedWord(
            word: word.word,
            pinyin: word.pinyin,
            meaning: word.meaning,
          ),
        );
      }
    }
    final byDay = <DateTime, List<StudiedLesson>>{};
    for (final entry in byClip.entries) {
      final clip = entry.key;
      final time = DateTime.fromMillisecondsSinceEpoch(clip.createdAt);
      final day = DateTime(time.year, time.month, time.day);
      byDay
          .putIfAbsent(day, () => [])
          .add(
            StudiedLesson(
              lessonId: clip.id,
              title: clip.displayName,
              savedAt: time,
              words: entry.value,
            ),
          );
    }
    return [
      for (final entry in byDay.entries)
        LearnedWordsDay(day: entry.key, lessons: entry.value),
    ];
  }
}
