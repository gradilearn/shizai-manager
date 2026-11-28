import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Menyalin file foto ke folder aplikasi. Null jika tidak ada / gagal.
Future<String?> copyPhotoFile(String? src) async {
  if (src == null || !File(src).existsSync()) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path,
        'product_${DateTime.now().millisecondsSinceEpoch}${p.extension(src)}');
    await File(src).copy(dest);
    return dest;
  } catch (_) {
    return null;
  }
}

Future<void> deleteFileQuiet(String? path) async {
  if (path == null) return;
  try {
    await File(path).delete();
  } catch (_) {}
}
