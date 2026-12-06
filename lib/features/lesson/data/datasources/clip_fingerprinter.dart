import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class ClipFingerprinter {
  const ClipFingerprinter();

  Future<String> fingerprint(String path) =>
      Isolate.run(() => _fingerprint(path));

  static Future<String> _fingerprint(String path) async {
    final file = await File(path).open();
    try {
      final size = await file.length();
      final window = min(1024 * 1024, size);
      final sizeBytes = ByteData(8)..setUint64(0, size);
      final bytes = BytesBuilder(copy: false)
        ..add(sizeBytes.buffer.asUint8List())
        ..add(await file.read(window));
      await file.setPosition(size - window);
      bytes.add(await file.read(window));
      return sha256.convert(bytes.takeBytes()).toString();
    } finally {
      await file.close();
    }
  }
}
