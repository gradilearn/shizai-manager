import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sub_product_form_page.dart';

/// Detail sub produk: bahan per bagian dalam bentuk accordion.
class SubProductDetailPage extends StatefulWidget {
  const SubProductDetailPage({super.key, required this.id});
  final int id;
  @override
  State<SubProductDetailPage> createState() => _SubProductDetailPageState();
}

class _SubProductDetailPageState extends State<SubProductDetailPage> {
  Rec? _sp;
  List<Rec> _items = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    dataVersion.addListener(_load);
    catsNotifier.addListener(_refresh);
    _load(touch: true);
  }

  @override
  void dispose() {
    dataVersion.removeListener(_load);
    catsNotifier.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _load({bool touch = false}) async {
    final sp = await AppDb.I.getSubProduct(widget.id);
    final items = await AppDb.I.getItems(widget.id);
    if (!mounted) return;
    if (sp == null) {
      Navigator.pop(context);
      return;
    }
    if (touch) {
      AppDb.I.touchProduct(toInt(sp['product_id'])).then((_) => bumpData());
    }
    setState(() {
      _sp = sp;
      _items = items;
      _loaded = true;
    });
  }

  List<Rec> _of(int catId) =>
      _items.where((e) => toInt(e['category_id']) == catId).toList();

  String _shareText() {
    final b = StringBuffer('PRODUK: ${s(_sp!['product_name'])}\n');
    b.writeln('Sub produk: ${s(_sp!['name'])}');
    for (final c in cats) {
      final list = _of(c.id);
      if (list.isEmpty) continue;
      b.writeln('\n${c.name}');
      for (final it in list) {
        final d = ItemDraft.fromRow(it);
        b.writeln('- ${d.name} — ${d.qtyText}');
      }
    }
    return b.toString().trim();
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: 'Hapus sub produk?',
        message: '"${s(_sp!['name'])}" beserta daftar bahannya akan dihapus.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    await AppDb.I.deleteSubProduct(widget.id);
    bumpData();
    if (mounted) {
      toast(context, 'Sub produk dihapus');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sp = _sp;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Sub Produk'),
        actions: [
          if (_loaded) ...[
            IconButton(
                tooltip: 'Bagikan',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => Share.share(_shareText(),
                    subject: '${s(sp!['product_name'])} - ${s(sp['name'])}')),
            IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => SubProductFormPage(
                            productId: toInt(sp!['product_id']),
                            subId: widget.id)))),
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
                    Text(s(sp!['product_name']),
                        style: const TextStyle(color: C.text2, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(s(sp['name']),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, color: C.text)),
                  ]),
                ),
                const SectionTitle('Kebutuhan Bahan'),
                for (final c in cats) _section(c),
              ],
            ),
    );
  }

  Widget _section(CatInfo c) {
    final list = _of(c.id);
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
            key: PageStorageKey('sec_${c.id}'),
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
                  child: Text('Belum ada bahan.', style: TextStyle(color: C.text2)),
                ),
              for (final r in list) _itemRow(ItemDraft.fromRow(r)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemRow(ItemDraft d) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration:
          const BoxDecoration(border: Border(top: BorderSide(color: C.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 12),
        Text(d.qtyText,
            style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
      ]),
    );
  }
}
