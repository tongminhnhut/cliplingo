import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:json_annotation/json_annotation.dart';

part 'clip_lesson_dto.g.dart';

/// The lesson JSON inside `choices[0].message.content`, shaped by
/// `kLessonJsonSchema`. Every field is nullable: the model output is
/// validated and cleaned in [ClipLessonDtoMapper.toEntity].
@JsonSerializable(createToJson: false)
class ClipLessonDto {
  const ClipLessonDto({this.sentences, this.vocabulary});

  factory ClipLessonDto.fromJson(Map<String, dynamic> json) =>
      _$ClipLessonDtoFromJson(json);

  final List<LessonSentenceDto>? sentences;
  final List<VocabEntryDto>? vocabulary;
}

@JsonSerializable(createToJson: false)
class LessonSentenceDto {
  const LessonSentenceDto({this.hanzi, this.pinyin, this.translation});

  factory LessonSentenceDto.fromJson(Map<String, dynamic> json) =>
      _$LessonSentenceDtoFromJson(json);

  final String? hanzi;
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
  /// Applies spec FR10 cleaning: trims every string, drops sentences with
  /// blank hanzi and vocabulary entries with a blank word or meaning,
  /// dedupes by word (first wins) and keeps the first [kMaxVocabEntries].
  ///
  /// Returns a [ClipLesson] whose sentences may be empty; the repository
  /// turns "0 sentences" into `LessonGenerationFailure`.
  ClipLesson toEntity() {
    final cleanedSentences = <LessonSentence>[];
    for (final dto in sentences ?? const <LessonSentenceDto>[]) {
      final hanzi = dto.hanzi?.trim() ?? '';
      if (hanzi.isEmpty) continue;
      cleanedSentences.add(
        LessonSentence(
          hanzi: hanzi,
          pinyin: dto.pinyin?.trim() ?? '',
          translation: dto.translation?.trim() ?? '',
        ),
      );
    }

    final cleanedVocabulary = <VocabEntry>[];
    final seenWords = <String>{};
    for (final dto in vocabulary ?? const <VocabEntryDto>[]) {
      if (cleanedVocabulary.length >= kMaxVocabEntries) break;
      final word = dto.word?.trim() ?? '';
      final meaning = dto.meaning?.trim() ?? '';
      if (word.isEmpty || meaning.isEmpty) continue;
      if (!seenWords.add(word)) continue;
      cleanedVocabulary.add(
        VocabEntry(
          word: word,
          pinyin: dto.pinyin?.trim() ?? '',
          meaning: meaning,
        ),
      );
    }

    return ClipLesson(
      sentences: cleanedSentences,
      vocabulary: cleanedVocabulary,
    );
  }
}
