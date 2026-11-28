import 'dart:io';

import 'package:flutter/material.dart';

import '../db.dart';
import '../files.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_form_page.dart';
import 'sub_product_detail_page.dart';
import 'sub_product_form_page.dart';

/// Detail produk: informasi produk dan daftar sub produk (mis. rasa).
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.id});
  final int id;
  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  Rec? _p;
  List<Rec> _subs = [];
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
    final subs = await AppDb.I.listSubProducts(widget.id);
    if (!mounted) return;
    if (pr == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _p = pr;
      _subs = subs;
      _loaded = true;
    });
  }

  Future<void> _deleteProduct() async {
    final ok = await confirm(context,
        title: 'Hapus produk?',
        message:
            '"${s(_p!['name'])}" beserta seluruh sub produk dan bahannya akan dihapus.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(widget.id);
    await deleteFileQuiet(photo);
    bumpData();
    if (mounted) {
      toast(context, 'Produk dihapus');
      Navigator.pop(context);
    }
  }

  Future<void> _addSub() async {
    final id = await Navigator.push<int>(
        context,
        MaterialPageRoute(
            builder: (_) => SubProductFormPage(productId: widget.id)));
    if (id != null && mounted) _openSub(id);
  }

  void _openSub(int id) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => SubProductDetailPage(id: id)));
  }

  void _editSub(Rec r) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                SubProductFormPage(productId: widget.id, subId: toInt(r['id']))));
  }

  Future<void> _copySub(Rec r) async {
    await AppDb.I.copySubProduct(toInt(r['id']));
    bumpData();
    if (mounted) toast(context, 'Sub produk berhasil dicopy');
  }

  Future<void> _deleteSub(Rec r) async {
    final ok = await confirm(context,
        title: 'Hapus sub produk?',
        message: '"${s(r['name'])}" beserta daftar bahannya akan dihapus.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    await AppDb.I.deleteSubProduct(toInt(r['id']));
    bumpData();
    if (mounted) toast(context, 'Sub produk dihapus');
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
                tooltip: 'Edit produk',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProductFormPage(productId: widget.id)))),
            IconButton(
                tooltip: 'Hapus produk',
                icon: const Icon(Icons.delete_outline),
                onPressed: _deleteProduct),
          ],
        ],
      ),
      floatingActionButton: _loaded
          ? FloatingActionButton.extended(
              onPressed: _addSub,
              icon: const Icon(Icons.add),
              label: const Text('Sub produk'),
            )
          : null,
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
                              height: 160, width: double.infinity, fit: BoxFit.cover),
                        ),
                      ),
                    Text(s(pr['name']),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, color: C.text)),
                    _info('Nama Jepang', s(pr['japanese_name'])),
                    _info('Deskripsi', s(pr['description'])),
                  ]),
                ),
                SectionTitle('Sub produk (${_subs.length})'),
                if (_subs.isEmpty)
                  const AppCard(
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(
                          'Belum ada sub produk. Ketuk tombol "Sub produk" untuk menambahkan, misalnya tiap rasa.',
                          style: TextStyle(color: C.text2)),
                    ),
                  ),
                for (final sp in _subs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => _openSub(toInt(sp['id'])),
                      child: Row(children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                              color: C.soft, borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.layers_outlined, color: C.navy),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s(sp['name']),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: C.text)),
                                const SizedBox(height: 6),
                                Tag('${toInt(sp['item_count'])} bahan'),
                              ]),
                        ),
                        rowMenu(
                          onEdit: () => _editSub(sp),
                          onCopy: () => _copySub(sp),
                          onDelete: () => _deleteSub(sp),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
