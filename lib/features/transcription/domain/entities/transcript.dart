import 'package:equatable/equatable.dart';

/// The raw transcript of one clip.
final class Transcript extends Equatable {
  const Transcript({required this.text});

  /// Already trimmed by the data layer. May be empty (e.g. a silent clip).
  final String text;

  bool get isEmpty => text.isEmpty;

  @override
  List<Object?> get props => [text];
}
