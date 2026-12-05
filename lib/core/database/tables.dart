import 'package:drift/drift.dart';

class SavedClips extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fingerprint => text().unique()();
  TextColumn get displayName => text()();
  TextColumn get videoFile => text()();
  IntColumn get sizeBytes => integer()();
  IntColumn get createdAt => integer()();
}

@DataClassName('StoredLessonLine')
class LessonLines extends Table {
  IntColumn get clipId => integer().references(
    SavedClips,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get lineIndex => integer()();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  TextColumn get hanzi => text()();
  TextColumn get pinyin => text()();
  TextColumn get translation => text()();

  @override
  Set<Column<Object>> get primaryKey => {clipId, lineIndex};
}

@DataClassName('StoredVocabEntry')
class VocabEntries extends Table {
  IntColumn get clipId => integer().references(
    SavedClips,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer()();
  TextColumn get word => text()();
  TextColumn get pinyin => text()();
  TextColumn get meaning => text()();

  @override
  Set<Column<Object>> get primaryKey => {clipId, position};
}
