import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:cliplingo/features/lesson/domain/entities/saved_lesson.dart';

abstract interface class SavedLessonRepository {
  Future<Result<String>> fingerprintOf(String clipPath);
  Future<Result<SavedLesson?>> findByFingerprint(String fingerprint);
  Future<Result<SavedLesson?>> findById(int id);
  Future<Result<SavedLesson>> save({
    required String sourceClipPath,
    required String fingerprint,
    required String displayName,
    required ClipLesson lesson,
  });
}
