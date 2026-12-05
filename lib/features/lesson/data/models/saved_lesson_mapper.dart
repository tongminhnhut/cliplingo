import 'package:cliplingo/core/database/app_database.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';

extension StoredLessonLineMapping on StoredLessonLine {
  LessonLine toDomain() => LessonLine(
    index: lineIndex,
    start: Duration(milliseconds: startMs),
    end: Duration(milliseconds: endMs),
    hanzi: hanzi,
    pinyin: pinyin,
    translation: translation,
  );
}

extension StoredVocabEntryMapping on StoredVocabEntry {
  VocabEntry toDomain() => VocabEntry(
    word: word,
    pinyin: pinyin,
    meaning: meaning,
  );
}
