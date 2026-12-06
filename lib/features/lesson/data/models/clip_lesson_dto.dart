import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/transcript_segment.dart';
import 'package:json_annotation/json_annotation.dart';

part 'clip_lesson_dto.g.dart';

/// The lesson JSON inside `choices[0].message.content`, shaped by
/// `kLessonJsonSchema`. Every field is nullable: the model output is
/// validated, cleaned and merged in [ClipLessonDtoMapper.toEntity].
@JsonSerializable(createToJson: false)
class ClipLessonDto {
  const ClipLessonDto({this.segments, this.vocabulary, this.sceneTransform});

  factory ClipLessonDto.fromJson(Map<String, dynamic> json) =>
      _$ClipLessonDtoFromJson(json);

  final List<SegmentLessonDto>? segments;
  final List<VocabEntryDto>? vocabulary;

  /// Transformative reframing caption (TASK-007 spec FR1/FR2); cleaned in
  /// [ClipLessonDtoMapper.toEntity] (FR3).
  final String? sceneTransform;
}

/// The AI's pinyin and translation for the input segment with this [id]
/// (TASK-004 spec "API contract" §2).
@JsonSerializable(createToJson: false)
class SegmentLessonDto {
  const SegmentLessonDto({this.id, this.pinyin, this.translation});

  factory SegmentLessonDto.fromJson(Map<String, dynamic> json) =>
      _$SegmentLessonDtoFromJson(json);

  final int? id;
  final String? pinyin;
  final String? translation;
}

@JsonSerializable(createToJson: false)
class VocabEntryDto {
  const VocabEntryDto({this.word, this.pinyin, this.meaning});

  factory VocabEntryDto.fromJson(Map<String, dynamic> json) =>
      _$VocabEntryDtoFromJson(json);

  final String? word;
  final String? pinyin;
  final String? meaning;
}

extension ClipLessonDtoMapper on ClipLessonDto {
  /// Merges the AI output into [source] by id (TASK-004 spec FR11, "API
  /// contract" §2 "Merge"): one [LessonLine] per source segment (same
  /// index, start, end; hanzi = the source text), filled from the **first**
  /// [SegmentLessonDto] with a matching id (trimmed). Unknown ids and
  /// later duplicates are ignored. Vocabulary: [cleanVocabulary].
  ///
  /// May return a lesson with `alignedCount == 0`; the repository turns
  /// that into `LessonGenerationFailure`.
  ClipLesson toEntity(List<TranscriptSegment> source) {
    final byId = <int, SegmentLessonDto>{};
    for (final dto in segments ?? const <SegmentLessonDto>[]) {
      final id = dto.id;
      if (id == null) continue;
      byId.putIfAbsent(id, () => dto);
    }

    final lines = [
      for (final segment in source) _lineFor(segment, byId[segment.index]),
    ];

    return ClipLesson(
      lines: lines,
      vocabulary: cleanVocabulary(),
      sceneTransform: sceneTransform?.trim() ?? '',
    );
  }

  static LessonLine _lineFor(TranscriptSegment segment, SegmentLessonDto? dto) {
    if (dto == null) return LessonLine.fromSegment(segment);
    return LessonLine(
      index: segment.index,
      start: segment.start,
      end: segment.end,
      hanzi: segment.text,
      pinyin: dto.pinyin?.trim() ?? '',
      translation: dto.translation?.trim() ?? '',
    );
  }

  /// TASK-003 spec FR10 cleaning (unchanged): trims every string, drops
  /// entries with a blank word or meaning, dedupes by word (first wins)
  /// and keeps the first [kMaxVocabEntries].
  List<VocabEntry> cleanVocabulary() {
    final cleaned = <VocabEntry>[];
    final seenWords = <String>{};
    for (final dto in vocabulary ?? const <VocabEntryDto>[]) {
      if (cleaned.length >= kMaxVocabEntries) break;
      final word = dto.word?.trim() ?? '';
      final meaning = dto.meaning?.trim() ?? '';
      if (word.isEmpty || meaning.isEmpty) continue;
      if (!seenWords.add(word)) continue;
      cleaned.add(
        VocabEntry(
          word: word,
          pinyin: dto.pinyin?.trim() ?? '',
          meaning: meaning,
        ),
      );
    }
    return cleaned;
  }
}
