import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../files.dart';
import '../l10n.dart';
import '../models.dart';
import '../widgets.dart';
import 'product_detail_page.dart';
import 'product_form_page.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Rec> _rows = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    dataVersion.removeListener(_load);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await AppDb.I.listProducts(_search.text);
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

  void _openDetail(int id) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductDetailPage(id: id)));
  }

  Future<void> _add() async {
    final id = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => const ProductFormPage()));
    if (id != null && mounted) _openDetail(id);
  }

  Future<void> _edit(Rec r) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductFormPage(productId: toInt(r['id']))));
  }

  Future<void> _copy(Rec r) async {
    final newId = await AppDb.I.copyProduct(toInt(r['id']), suffix: tr('copy_suffix'));
    final photo = await copyPhotoFile(r['photo_path'] as String?);
    if (photo != null) await AppDb.I.setPhoto(newId, photo);
    bumpData();
    if (mounted) toast(context, tr('product_copied'));
  }

  Future<void> _delete(Rec r) async {
    final ok = await confirm(context,
        title: tr('delete_product'),
        message: tr('delete_product_msg', [s(r['name'])]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(toInt(r['id']));
    await deleteFileQuiet(photo);
    bumpData();
    if (mounted) toast(context, tr('product_deleted'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('tab_products'))),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: tr('new_product'),
        child: const Icon(Icons.add),
      ),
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
                  ? EmptyState(
                      Icons.inventory_2_outlined,
                      _search.text.isEmpty ? tr('no_products') : tr('not_found'),
                      subtitle: _search.text.isEmpty
                          ? tr('no_products_hint')
                          : null)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final r = _rows[i];
                        return ProductCard(
                          row: r,
                          onTap: () => _openDetail(toInt(r['id'])),
                          menu: rowMenu(
                            onEdit: () => _edit(r),
                            onCopy: () => _copy(r),
                            onDelete: () => _delete(r),
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
