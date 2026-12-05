import 'dart:io';

import 'package:path_provider/path_provider.dart';

class ClipFileStore {
  ClipFileStore({Future<Directory> Function()? baseDirectory})
    : _baseDirectory = baseDirectory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDirectory;

  Future<String> copyIn(String sourcePath, String fingerprint) async {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(fingerprint)) {
      throw const FormatException('Invalid fingerprint');
    }
    final name = File(sourcePath).uri.pathSegments.last;
    final extension = RegExp(
      r'\.([a-zA-Z0-9]{1,10})$',
    ).firstMatch(name)?.group(1)?.toLowerCase();
    final relative = 'clips/$fingerprint.${extension ?? 'mp4'}';
    final base = await _baseDirectory();
    final destination = File('${base.path}/$relative');
    await destination.parent.create(recursive: true);
    // A rename keeps partial copies from becoming playable files.
    final staging = await destination.parent.createTemp('pending-');
    try {
      final temp = await File(sourcePath).copy('${staging.path}/video');
      await temp.rename(destination.path);
    } finally {
      try {
        await staging.delete(recursive: true);
      } on FileSystemException {
        // The private staging directory is never referenced by a lesson.
      }
    }
    return relative;
  }

  Future<String?> resolve(String relative) async {
    final base = await _baseDirectory();
    final file = File('${base.path}/$relative');
    return file.existsSync() ? file.path : null;
  }

  Future<void> delete(String relative) async {
    final path = await resolve(relative);
    if (path != null) await File(path).delete();
  }
}
