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
    this.sceneTransform,
  });

  final int id;
  final String fingerprint;
  final String displayName;
  final String? videoPath;
  final ClipLesson lesson;
  final DateTime createdAt;

  /// Transformative "reimagined scene" caption (TASK-007 spec FR5). `null`
  /// means this row predates TASK-007 or the caption was absent/blank
  /// (FR7, AC4); the UI shows no card in either case.
  final String? sceneTransform;

  @override
  List<Object?> get props => [
    id,
    fingerprint,
    displayName,
    videoPath,
    lesson,
    createdAt,
    sceneTransform,
  ];
}
