import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets.dart';

/// Isi dengan alamat file version.json Anda (wajib https).
/// Contoh: https://raw.githubusercontent.com/USERNAME/REPO/main/version.json
const String kUpdateUrl = 'https://raw.githubusercontent.com/gradilearn/shizai-manager/main/version.json';

class UpdateInfo {
  UpdateInfo(this.build, this.version, this.apkUrl, this.notes);
  final int build;
  final String version;
  final String apkUrl;
  final String notes;
}

class Updater {
  /// Mengembalikan info jika ada versi lebih baru, null jika sudah terbaru.
  static Future<UpdateInfo?> check() async {
    if (kUpdateUrl.isEmpty) {
      throw const FormatException('Alamat pembaruan (kUpdateUrl) belum diisi.');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(kUpdateUrl));
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw HttpException('Server menjawab ${res.statusCode}');
      }
      final body = await res.transform(utf8.decoder).join();
      final j = jsonDecode(body) as Map<String, dynamic>;
      final remote = (j['build'] as num).toInt();
      final local =
          int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
      if (remote <= local) return null;
      return UpdateInfo(
          remote, '${j['version'] ?? ''}', '${j['apk_url']}', '${j['notes'] ?? ''}');
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> download(
      UpdateInfo u, void Function(double) onProgress) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/shizai_update_${u.build}.apk');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(u.apkUrl));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('Unduhan gagal (${res.statusCode})');
      }
      final total = res.contentLength;
      var got = 0;
      final sink = file.openWrite();
      await for (final chunk in res) {
        got += chunk.length;
        sink.add(chunk);
        if (total > 0) onProgress(got / total);
      }
      await sink.close();
      return file.path;
    } finally {
      client.close(force: true);
    }
  }

  /// Membuka installer Android. Mengembalikan pesan error, atau null jika berhasil dibuka.
  static Future<String?> install(String path) async {
    final r = await OpenFilex.open(path,
        type: 'application/vnd.android.package-archive');
    return r.type == ResultType.done ? null : r.message;
  }
}

/// Alur lengkap: cek -> konfirmasi -> unduh -> buka installer.
/// manual = true menampilkan pesan juga saat sudah terbaru / gagal cek.
Future<void> runUpdateFlow(BuildContext context, {bool manual = false}) async {
  UpdateInfo? info;
  try {
    info = await Updater.check();
  } catch (e) {
    if (manual && context.mounted) {
      toast(context, 'Tidak dapat memeriksa pembaruan. Periksa koneksi internet.');
    }
    return;
  }
  if (!context.mounted) return;
  if (info == null) {
    if (manual) toast(context, 'Aplikasi sudah versi terbaru');
    return;
  }

  final notes = info.notes.isEmpty ? '' : '\n\n${info.notes}';
  final ok = await confirm(context,
      title: 'Pembaruan tersedia',
      message: 'Versi ${info.version}$notes\n\nData Anda tetap aman.',
      ok: 'Update');
  if (!ok || !context.mounted) return;

  final progress = ValueNotifier<double>(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Mengunduh pembaruan'),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (_, v, __) => LinearProgressIndicator(value: v > 0 ? v : null),
        ),
      ),
    ),
  );

  String? error;
  String? path;
  try {
    path = await Updater.download(info, (v) => progress.value = v);
  } catch (e) {
    error = '$e';
  }
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  progress.dispose();
  if (!context.mounted) return;
  if (error != null || path == null) {
    toast(context, 'Unduhan gagal. Coba lagi nanti.');
    return;
  }
  final msg = await Updater.install(path);
  if (msg != null && context.mounted) {
    toast(context,
        'Tidak bisa membuka installer. Izinkan "Pasang aplikasi tidak dikenal" untuk SHIZAI MANAGER lalu coba lagi.');
  }
}

/// Dipanggil saat aplikasi dibuka; maksimal sekali per 12 jam dan diam jika offline.
Future<void> maybeAutoCheck(BuildContext context) async {
  if (kUpdateUrl.isEmpty) return;
  try {
    final p = await SharedPreferences.getInstance();
    final last = p.getInt('last_update_check') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - last < 12 * 3600 * 1000) return;
    await p.setInt('last_update_check', now);
  } catch (_) {}
  if (context.mounted) await runUpdateFlow(context);
}
