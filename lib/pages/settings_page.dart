import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backup.dart';
import '../db.dart';
import '../l10n.dart';
import '../theme.dart';
import '../updater.dart';
import '../widgets.dart';
import 'master_page.dart';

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
        title: Text(tr('greet_name_title')),
        content: TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: tr('your_name'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: Text(tr('save'))),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('user_name', v);
    setState(() => _name = v);
    bumpData();
    if (mounted) toast(context, tr('saved'));
  }

  Future<void> _pickLang() async {
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('language')),
        children: [
          RadioGroup<String>(
            groupValue: langNotifier.value,
            onChanged: (x) => Navigator.pop(ctx, x),
            child: Column(children: [
              for (final e in kLangNames.entries)
                RadioListTile<String>(value: e.key, title: Text(e.value)),
            ]),
          ),
        ],
      ),
    );
    if (v != null) await setLang(v);
  }

  Future<void> _pickTheme() async {
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('theme')),
        children: [
          RadioGroup<String>(
            groupValue: themeModeNotifier.value,
            onChanged: (x) => Navigator.pop(ctx, x),
            child: Column(children: [
              for (final k in ['system', 'light', 'dark'])
                RadioListTile<String>(value: k, title: Text(tr('theme_$k'))),
            ]),
          ),
        ],
      ),
    );
    if (v != null) await setThemeMode(v);
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) toast(context, tr('failed', ['$e']));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
        final path = await Backup.saveToDevice();
        if (path != null && mounted) toast(context, tr('backup_saved'));
      });

  Future<void> _share() => _run(Backup.share);

  Future<void> _import() => _run(() async {
        final BackupInfo? info;
        try {
          info = await Backup.pickAndParse();
        } on FormatException catch (e) {
          if (mounted) toast(context, trErr(e.message));
          return;
        }
        if (info == null || !mounted) return;

        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(tr('restore_title')),
            content: Text(tr('restore_msg',
                ['${info!.products}', '${info.materials}', info.exportedAt])),
            actionsOverflowDirection: VerticalDirection.down,
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'merge'),
                  child: Text(tr('merge'))),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'replace'),
                  style: TextButton.styleFrom(foregroundColor: C.danger),
                  child: Text(tr('replace_all'))),
            ],
          ),
        );
        if (choice == null || !mounted) return;

        if (choice == 'replace') {
          final ok = await confirm(context,
              title: tr('replace_title'),
              message: tr('replace_msg'),
              ok: tr('replace_ok'),
              danger: true);
          if (!ok) return;
        }
        await AppDb.I.importAll(info.data, replace: choice == 'replace');
        bumpData();
        if (mounted) toast(context, tr('restored'));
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
              child: Icon(icon, color: C.fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15, color: C.text)),
                Text(sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: C.text2, fontSize: 13)),
              ]),
            ),
            Icon(Icons.chevron_right, color: C.text2),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('tab_settings'))),
      body: Stack(children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            SectionTitle(tr('general')),
            _tile(Icons.person_outline, tr('greet_name'),
                _name.isEmpty ? tr('not_set') : _name, _editName),
            _tile(Icons.language, tr('language'), kLangNames[langNotifier.value] ?? '',
                _pickLang),
            _tile(Icons.dark_mode_outlined, tr('theme'),
                tr('theme_${themeModeNotifier.value}'), _pickTheme),
            _tile(Icons.layers_outlined, tr('materials'), tr('materials_sub'), () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MasterPage()));
            }),
            SectionTitle(tr('backup')),
            _tile(Icons.save_alt, tr('export'), tr('export_sub'), _export),
            _tile(Icons.ios_share, tr('share_backup'), tr('share_backup_sub'), _share),
            _tile(Icons.restore, tr('import'), tr('import_sub'), _import),
            SectionTitle(tr('updates')),
            _tile(
                Icons.system_update,
                tr('check_update'),
                _ver.isEmpty ? tr('check_update_sub') : tr('current_version', [_ver]),
                () {
              runUpdateFlow(context, manual: true);
            }),
            SectionTitle(tr('about')),
            AppCard(
              child: SizedBox(
                width: double.infinity,
                child: Text(tr('about_text'),
                    style: TextStyle(color: C.text2, height: 1.4)),
              ),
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