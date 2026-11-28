import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backup.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';
import 'master_page.dart';
import '../updater.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _name = '';
  bool _busy = false;
  String _ver = '';

  @override
  void initState() {
    super.initState();
    _loadName();
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => _ver = '${i.version} (build ${i.buildNumber})');
    });
  }

  Future<void> _loadName() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) setState(() => _name = p.getString('user_name') ?? '');
    } catch (_) {}
  }

  Future<void> _editName() async {
    final c = TextEditingController(text: _name);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Nama untuk sapaan'),
        content: TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Nama Anda')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('Simpan')),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('user_name', v);
    setState(() => _name = v);
    bumpData();
    if (mounted) toast(context, 'Pengaturan disimpan');
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) toast(context, 'Gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
        final path = await Backup.saveToDevice();
        if (path != null && mounted) toast(context, 'Backup berhasil disimpan');
      });

  Future<void> _share() => _run(Backup.share);

  Future<void> _import() => _run(() async {
        final BackupInfo? info;
        try {
          info = await Backup.pickAndParse();
        } on FormatException catch (e) {
          if (mounted) toast(context, e.message);
          return;
        }
        if (info == null || !mounted) return;

        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            title: const Text('Restore data?'),
            content: Text(
                'File berisi ${info!.products} produk dan ${info.materials} material '
                '(diekspor ${info.exportedAt}).\n\n'
                '• Gabungkan: data saat ini tetap, data backup ditambahkan.\n'
                '• Ganti semua: SEMUA data saat ini dihapus dan diganti isi backup.'),
            actionsOverflowDirection: VerticalDirection.down,
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'merge'),
                  child: const Text('Gabungkan')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'replace'),
                  style: TextButton.styleFrom(foregroundColor: C.danger),
                  child: const Text('Ganti semua')),
            ],
          ),
        );
        if (choice == null || !mounted) return;

        if (choice == 'replace') {
          final ok = await confirm(context,
              title: 'Yakin ganti semua data?',
              message:
                  'Seluruh produk dan material saat ini akan dihapus permanen. '
                  'Disarankan melakukan Export terlebih dahulu.',
              ok: 'Ya, ganti',
              danger: true);
          if (!ok) return;
        }
        await AppDb.I.importAll(info.data, replace: choice == 'replace');
        bumpData();
        if (mounted) toast(context, 'Data berhasil dipulihkan');
      });

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          onTap: _busy ? null : onTap,
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: C.soft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: C.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15, color: C.text)),
                Text(sub, style: const TextStyle(color: C.text2, fontSize: 13)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: C.text2),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: Stack(children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const SectionTitle('Umum'),
            _tile(Icons.person_outline, 'Nama sapaan',
                _name.isEmpty ? 'Belum diatur' : _name, _editName),
            _tile(Icons.layers_outlined, 'Master Shizai',
                'Kelola daftar material terdaftar', () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MasterPage()));
            }),
            const SectionTitle('Backup data'),
            _tile(Icons.save_alt, 'Export ke JSON',
                'Simpan seluruh data ke perangkat', _export),
            _tile(Icons.ios_share, 'Bagikan backup',
                'Kirim file JSON lewat aplikasi lain', _share),
            _tile(Icons.restore, 'Import dari JSON',
                'Pulihkan data — selalu meminta konfirmasi', _import),
            const SectionTitle('Pembaruan'),
            _tile(Icons.system_update, 'Periksa pembaruan',
                _ver.isEmpty ? 'Unduh versi terbaru bila tersedia' : 'Versi saat ini $_ver',
                () {
              runUpdateFlow(context, manual: true);
            }),
            const SectionTitle('Tentang'),
            const AppCard(
              child: Text(
                  'SHIZAI MANAGER\nDatabase referensi material produksi (BOM). '
                  'Semua data tersimpan lokal di perangkat dan bekerja tanpa internet.\n\n'
                  'Catatan: foto produk tidak ikut di backup JSON.',
                  style: TextStyle(color: C.text2, height: 1.4)),
            ),
          ],
        ),
        if (_busy)
          const Positioned.fill(
            child: ColoredBox(
                color: Color(0x33000000),
                child: Center(child: CircularProgressIndicator())),
          ),
      ]),
    );
  }
}
