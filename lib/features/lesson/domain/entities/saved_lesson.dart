import 'package:cliplingo/features/lesson/domain/entities/clip_lesson.dart';
import 'package:equatable/equatable.dart';

final class SavedLesson extends Equatable {
  const SavedLesson({
    required this.id,
    required this.fingerprint,
    required this.displayName,
    required this.videoPath,
    required this.lesson,
    required this.createdAt,
  });

  final int id;
  final String fingerprint;
  final String displayName;
  final String? videoPath;
  final ClipLesson lesson;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    fingerprint,
    displayName,
    videoPath,
    lesson,
    createdAt,
  ];
}
