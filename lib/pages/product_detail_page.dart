import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_form_page.dart';

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.id});
  final int id;
  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  Rec? _p;
  List<Rec> _items = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    AppDb.I.touchProduct(widget.id).then((_) => bumpData());
    dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    dataVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final pr = await AppDb.I.getProduct(widget.id);
    final items = await AppDb.I.getItems(widget.id);
    if (!mounted) return;
    if (pr == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _p = pr;
      _items = items;
      _loaded = true;
    });
  }

  String _shareText() {
    final pr = _p!;
    final b = StringBuffer('PRODUK: ${s(pr['name'])}\n');
    if (s(pr['japanese_name']).isNotEmpty) b.writeln('Nama Jepang: ${s(pr['japanese_name'])}');
    if (s(pr['category']).isNotEmpty) b.writeln('Kategori: ${s(pr['category'])}');
    for (final c in kCats) {
      final list = _items.where((e) => toInt(e['category_id']) == c.id).toList();
      if (list.isEmpty) continue;
      b.writeln('\n${c.name}');
      for (final it in list) {
        final d = ItemDraft.fromRow(it);
        b.write('- ${d.name} — ${d.qtyText}');
        b.writeln();
      }
    }
    return b.toString().trim();
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: 'Hapus produk?',
        message: '"${s(_p!['name'])}" beserta daftar materialnya akan dihapus.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(widget.id);
    if (photo != null) {
      try {
        await File(photo).delete();
      } catch (_) {}
    }
    bumpData();
    if (mounted) {
      toast(context, 'Produk dihapus');
      Navigator.pop(context);
    }
  }

  Widget _info(String label, String v) => v.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 96,
                child: Text(label,
                    style: const TextStyle(color: C.text2, fontSize: 13))),
            Expanded(child: Text(v, style: const TextStyle(color: C.text))),
          ]),
        );

  @override
  Widget build(BuildContext context) {
    final pr = _p;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: [
          if (_loaded) ...[
            IconButton(
                tooltip: 'Bagikan',
                icon: const Icon(Icons.share_outlined),
                onPressed: () =>
                    Share.share(_shareText(), subject: s(pr!['name']))),
            IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProductFormPage(productId: widget.id)))),
            IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete),
          ],
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (pr!['photo_path'] != null &&
                        File(s(pr['photo_path'])).existsSync())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(File(s(pr['photo_path'])),
                              height: 180, width: double.infinity, fit: BoxFit.cover),
                        ),
                      ),
                    Text(s(pr['name']),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, color: C.text)),
                    _info('Nama Jepang', s(pr['japanese_name'])),
                    _info('Kategori', s(pr['category'])),
                    _info('Deskripsi', s(pr['description'])),
                  ]),
                ),
                const SectionTitle('Kebutuhan Shizai'),
                for (final c in kCats) _section(c),
              ],
            ),
    );
  }

  Widget _section(Cat c) {
    final list = _items.where((e) => toInt(e['category_id']) == c.id).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: C.border)),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: list.isNotEmpty,
            leading: Icon(c.icon, color: C.navy),
            title: Text(c.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            trailing: Tag('${list.length}'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Text('Belum ada shizai.',
                      style: TextStyle(color: C.text2)),
                ),
              for (final r in list) _itemRow(ItemDraft.fromRow(r)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemRow(ItemDraft d) {
    final sub = d.spec;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: C.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (sub.isNotEmpty)
              Text(sub, style: const TextStyle(color: C.text2, fontSize: 13)),
            if (d.note.isNotEmpty)
              Text(d.note,
                  style: const TextStyle(
                      color: C.text2, fontSize: 13, fontStyle: FontStyle.italic)),
          ]),
        ),
        const SizedBox(width: 12),
        Text(d.qtyText,
            style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
      ]),
    );
  }
}
