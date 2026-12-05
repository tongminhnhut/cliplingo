import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';

abstract interface class LessonHistoryRepository {
  Stream<Result<List<LearnedWordsDay>>> watchByDay();
}
