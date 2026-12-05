import 'package:cliplingo/core/theme/app_theme.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_sentence_card.dart';
import 'package:cliplingo/features/lesson/presentation/widgets/lesson_vocab_section.dart';
import 'package:flutter/material.dart';

/// Lazy list: one sentence card per sentence, then the "New words"
/// section (plan item #4). `ListView.builder` keeps this cheap for the 20
/// sentences / 10 words case (spec AC20, NFR8).
class LessonContentView extends StatelessWidget {
  const LessonContentView({required this.lesson, super.key});

  final ClipLesson lesson;

  @override
  Widget build(BuildContext context) {
    final sentences = lesson.sentences;
    return ListView.builder(
      padding: const EdgeInsets.only(top: Spacing.s8),
      // +1 for the trailing "New words" section.
      itemCount: sentences.length + 1,
      itemBuilder: (context, index) {
        if (index < sentences.length) {
          return LessonSentenceCard(sentence: sentences[index]);
        }
        return LessonVocabSection(entries: lesson.vocabulary);
      },
    );
  }
}
