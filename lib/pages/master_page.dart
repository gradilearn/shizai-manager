import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Kelola Master Shizai: daftar semua material yang bisa dipakai ulang.
class MasterPage extends StatefulWidget {
  const MasterPage({super.key});
  @override
  State<MasterPage> createState() => _MasterPageState();
}

class _MasterPageState extends State<MasterPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Rec> _rows = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await AppDb.I.listMaterials(_search.text);
    if (!mounted) return;
    setState(() {
      _rows = r;
      _loaded = true;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _load);
  }

  Future<void> _edit([Rec? m]) async {
    final name = TextEditingController(text: s(m?['name']));
    int cat = m == null ? 1 : toInt(m['category_id']);
    final key = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: Text(m == null ? 'Shizai baru' : 'Edit shizai'),
          content: SingleChildScrollView(
            child: Form(
              key: key,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nama shizai *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: cat,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in kCats)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: m == null ? (v) => setD(() => cat = v ?? cat) : null,
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            TextButton(
                onPressed: () {
                  if (key.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final err = await AppDb.I.saveMaterial(
          id: m == null ? null : toInt(m['id']),
          name: name.text,
          categoryId: cat);
      if (!mounted) return;
      if (err != null) {
        toast(context, err);
      } else {
        toast(context, 'Shizai berhasil disimpan');
        bumpData();
        _load();
      }
    }
    name.dispose();
  }

  Future<void> _delete(Rec m) async {
    final ok = await confirm(context,
        title: 'Hapus shizai?',
        message: '"${s(m['name'])}" akan dihapus dari Master Shizai.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    final err = await AppDb.I.deleteMaterial(toInt(m['id']));
    if (!mounted) return;
    if (err != null) {
      toast(context, err);
    } else {
      toast(context, 'Shizai dihapus');
      bumpData();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Master Shizai')),
      floatingActionButton: FloatingActionButton(
          onPressed: () => _edit(),
          tooltip: 'Tambah shizai',
          child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _search, hint: 'Cari shizai', onChanged: _onSearch),
        ),
        Expanded(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
                  ? const EmptyState(Icons.layers_outlined, 'Master kosong',
                      subtitle:
                          'Material akan muncul di sini saat ditambahkan ke produk.')
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = _rows[i];
                                        return AppCard(
                          onTap: () => _edit(m),
                          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                          child: Row(children: [
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s(m['name']),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15)),
                                    const SizedBox(height: 6),
                                    Wrap(spacing: 6, runSpacing: 6, children: [
                                      Tag(catById(toInt(m['category_id'])).code),
                                      Tag('${toInt(m['used_by'])} produk'),
                                    ]),
                                  ]),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(Icons.delete_outline, color: C.danger),
                              onPressed: () => _delete(m),
                            ),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
