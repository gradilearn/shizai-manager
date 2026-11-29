import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Daftar semua nama bahan yang pernah dipakai (untuk saran penulisan seragam).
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
    final key = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(m == null ? tr('new_material') : tr('edit_material')),
        content: SingleChildScrollView(
          child: Form(
            key: key,
            child: TextFormField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr('material_name')),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? tr('required') : null,
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('cancel'))),
          TextButton(
              onPressed: () {
                if (key.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(tr('save'))),
        ],
      ),
    );

    if (ok == true) {
      final err = await AppDb.I.saveMaterial(
          id: m == null ? null : toInt(m['id']), name: name.text);
      if (!mounted) return;
      if (err != null) {
        toast(context, trErr(err));
      } else {
        toast(context, tr('saved'));
        bumpData();
        _load();
      }
    }
    name.dispose();
  }

  Future<void> _delete(Rec m) async {
    final ok = await confirm(context,
        title: tr('delete_material'),
        message: tr('delete_material_msg', [s(m['name'])]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    final err = await AppDb.I.deleteMaterial(toInt(m['id']));
    if (!mounted) return;
    if (err != null) {
      toast(context, trErr(err));
    } else {
      toast(context, tr('deleted'));
      bumpData();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('materials'))),
      floatingActionButton: FloatingActionButton(
          onPressed: () => _edit(),
          tooltip: tr('new_material'),
          child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _search, hint: tr('search'), onChanged: _onSearch),
        ),
        Expanded(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
                  ? EmptyState(Icons.layers_outlined, tr('materials_empty'),
                      subtitle: tr('materials_empty_hint'))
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
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                            color: C.text)),
                                    const SizedBox(height: 6),
                                    Tag(tr('n_products', ['${toInt(m['used_by'])}'])),
                                  ]),
                            ),
                            IconButton(
                              tooltip: tr('delete'),
                              icon: Icon(Icons.delete_outline, color: C.danger),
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
