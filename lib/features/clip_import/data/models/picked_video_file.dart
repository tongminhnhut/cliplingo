/// Plugin-free snapshot of what the picker returned, so the repository can
/// be unit-tested without `file_picker`.
final class PickedVideoFile {
  const PickedVideoFile({
    required this.path,
    required this.name,
    required this.size,
    this.extension,
  });

  /// Local path, or null when the platform gave no local file.
  final String? path;

  final String name;

  /// Size in bytes.
  final int size;

  /// Extension without the dot, as reported by the picker (any case), or
  /// null.
  final String? extension;
}
