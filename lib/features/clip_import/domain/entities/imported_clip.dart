import 'package:equatable/equatable.dart';

/// A local video the user picked. Duration is not known here: the player
/// reports it after initializing (see ADR-0002).
final class ImportedClip extends Equatable {
  const ImportedClip({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.extension,
  });

  /// Absolute local path (file_picker cache copy). Never log it.
  final String path;

  /// Display file name, e.g. `episode1.mp4`. Never log it at info level.
  final String name;

  final int sizeBytes;

  /// Lower-case, without the dot, e.g. `mp4`.
  final String extension;

  @override
  List<Object?> get props => [path, name, sizeBytes, extension];
}
