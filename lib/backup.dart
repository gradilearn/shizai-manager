import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'db.dart';

class BackupInfo {
  BackupInfo(this.data, this.products, this.materials, this.exportedAt);
  final Map data;
  final int products;
  final int materials;
  final String exportedAt;
}

class Backup {
  static String _fileName() {
    final n = DateTime.now();
    String t(int v) => v.toString().padLeft(2, '0');
    return 'shizai_backup_${n.year}${t(n.month)}${t(n.day)}_${t(n.hour)}${t(n.minute)}.json';
  }

  static Future<String> _json() async {
    final data = await AppDb.I.exportAll();
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// Menyimpan ke lokasi pilihan pengguna. Mengembalikan null jika dibatalkan.
  static Future<String?> saveToDevice() async {
    final bytes = Uint8List.fromList(utf8.encode(await _json()));
    return FilePicker.platform.saveFile(
      dialogTitle: 'Simpan backup',
      fileName: _fileName(),
      bytes: bytes,
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
  }

  static Future<void> share() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${_fileName()}');
    await f.writeAsString(await _json());
    await Share.shareXFiles([XFile(f.path)], subject: 'Backup SHIZAI MANAGER');
  }

  /// Memilih file & memvalidasi. Null jika dibatalkan; melempar FormatException
  /// jika file tidak valid. Tidak mengubah database.
  static Future<BackupInfo?> pickAndParse() async {
    final res = await FilePicker.platform
        .pickFiles(type: FileType.any, withData: true, allowMultiple: false);
    if (res == null || res.files.isEmpty) return null;
    final bytes = res.files.single.bytes;
    if (bytes == null) throw const FormatException('File tidak dapat dibaca.');
    return parse(utf8.decode(bytes, allowMalformed: true));
  }

  static BackupInfo parse(String text) {
    final clean = text.startsWith('﻿') ? text.substring(1) : text;
    final Object? d;
    try {
      d = jsonDecode(clean);
    } catch (_) {
      throw const FormatException('File bukan JSON yang valid.');
    }
    if (d is! Map ||
        d['app'] != 'SHIZAI MANAGER' ||
        d['products'] is! List ||
        d['materials'] is! List ||
        d['product_materials'] is! List) {
      throw const FormatException('File bukan backup SHIZAI MANAGER.');
    }
    return BackupInfo(d, (d['products'] as List).length,
        (d['materials'] as List).length, '${d['exported_at'] ?? '-'}');
  }
}
