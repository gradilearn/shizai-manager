import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../db.dart';
import '../files.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_form_page.dart';

/// Detail produk: foto dan nama berdampingan, lalu bahan per bagian dan catatan.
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
    catsNotifier.addListener(_refresh);
    _load();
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

  Future<void> _load() async {
    final pr = await AppDb.I.getProduct(widget.id);
    if (!mounted) return;
    if (pr == null) {
      Navigator.pop(context);
      return;
    }
    final items = await AppDb.I.getItems(await AppDb.I.subOf(widget.id));
    if (!mounted) return;
    setState(() {
      _p = pr;
      _items = items;
      _loaded = true;
    });
  }

  List<Rec> _of(int catId) =>
      _items.where((e) => toInt(e['category_id']) == catId).toList();

  String _shareText() {
    final b = StringBuffer(s(_p!['name']));
    final jp = s(_p!['japanese_name']);
    if (jp.isNotEmpty) b.write(' ($jp)');
    b.writeln();
    for (final c in cats) {
      final list = _of(c.id);
      if (list.isEmpty) continue;
      b.writeln('\n${c.name}');
      for (final it in list) {
        final d = ItemDraft.fromRow(it);
        b.writeln('- ${d.name} — ${d.qtyText}');
      }
    }
    final note = s(_p!['description']);
    if (note.isNotEmpty) b.writeln('\n$note');
    return b.toString().trim();
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: tr('delete_product'),
        message: tr('delete_product_msg', [s(_p!['name'])]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(widget.id);
    await deleteFileQuiet(photo);
    bumpData();
    if (mounted) {
      toast(context, tr('product_deleted'));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pr = _p;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('product_detail')),
        actions: [
          if (_loaded) ...[
            IconButton(
                tooltip: tr('share'),
                icon: const Icon(Icons.share_outlined),
                onPressed: () =>
                    Share.share(_shareText(), subject: s(pr!['name']))),
            IconButton(
                tooltip: tr('edit'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProductFormPage(productId: widget.id)))),
            IconButton(
                tooltip: tr('delete'),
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
                  padding: const EdgeInsets.all(16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    ProductPhoto(path: pr!['photo_path'] as String?, size: 104),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s(pr['name']),
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: C.text)),
                            if (s(pr['japanese_name']).isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(s(pr['japanese_name']),
                                    style: TextStyle(color: C.text2, fontSize: 14)),
                              ),
                          ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                for (final c in cats)
                  if (_of(c.id).isNotEmpty) _section(c),
                if (cats.every((c) => _of(c.id).isEmpty))
                  AppCard(
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(tr('no_items'), style: TextStyle(color: C.text2)),
                    ),
                  ),
                if (s(pr['description']).isNotEmpty) ...[
                  SectionTitle(tr('note')),
                  AppCard(
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(s(pr['description']),
                          style: TextStyle(color: C.text, height: 1.4)),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _section(CatInfo c) {
    final list = _of(c.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: C.card,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: C.border)),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('sec_${c.id}'),
            initiallyExpanded: list.isNotEmpty,
            leading: Icon(c.icon, color: C.fg),
            title: Text(c.name,
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15, color: C.text)),
            trailing: Tag('${list.length}'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(tr('no_items'), style: TextStyle(color: C.text2)),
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
      decoration: BoxDecoration(border: Border(top: BorderSide(color: C.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Text(d.name,
              style: TextStyle(fontWeight: FontWeight.w600, color: C.text)),
        ),
        const SizedBox(width: 12),
        Text(d.qtyText,
            style: TextStyle(fontWeight: FontWeight.w700, color: C.fg)),
      ]),
    );
  }
}
