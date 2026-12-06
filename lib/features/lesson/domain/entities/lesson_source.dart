import 'package:equatable/equatable.dart';

sealed class LessonSource extends Equatable {
  const LessonSource();
}

final class ImportedClipSource extends LessonSource {
  const ImportedClipSource({required this.clipPath, required this.displayName});

  final String? clipPath;
  final String displayName;

  @override
  List<Object?> get props => [clipPath, displayName];
}

final class SavedLessonSource extends LessonSource {
  const SavedLessonSource(this.lessonId);

  final int lessonId;

  @override
  List<Object?> get props => [lessonId];
}
