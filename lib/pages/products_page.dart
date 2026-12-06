import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../files.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';
import 'product_form_page.dart';

/// Tab daftar: filter Produk / Resep / Shizai. Urutan item bisa digeser dengan gagang.
class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  int _mode = 0; // 0 = produk, 1 = resep, 2 = shizai
  List<Rec> _rows = [];
  bool _loaded = false;

  bool get _products => _mode < 2; // produk atau resep
  bool get _filtering => _search.text.trim().isNotEmpty;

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
    final r = _products
        ? await AppDb.I.listProducts(_search.text, kind: _mode)
        : await AppDb.I.listMaterials(_search.text);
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

  void _setMode(int m) {
    if (m == _mode) return;
    setState(() {
      _mode = m;
      _rows = [];
      _loaded = false;
    });
    _load();
  }

  /// Menyimpan urutan baru setelah item digeser (hanya saat tidak sedang mencari).
  Future<void> _reorder(int oldIndex, int newIndex) async {
    setState(() {
      final it = _rows.removeAt(oldIndex);
      _rows.insert(newIndex, it);
    });
    await AppDb.I.saveOrder(_products ? 'products' : 'materials',
        [for (final r in _rows) toInt(r['id'])]);
  }

  Widget _handle(int index) => ReorderableDragStartListener(
        index: index,
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Icon(Icons.drag_indicator, color: C.text2),
        ),
      );

  // ----------------------------------------------------------------- produk

  void _openDetail(int id) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductDetailPage(id: id)));
  }

  Future<void> _addProduct() async {
    final id = await Navigator.push<int>(context,
        MaterialPageRoute(builder: (_) => ProductFormPage(kind: _mode)));
    if (id != null && mounted) _openDetail(id);
  }

  Future<void> _editProduct(Rec r) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductFormPage(productId: toInt(r['id']))));
  }

  Future<void> _copyProduct(Rec r) async {
    final newId = await AppDb.I.copyProduct(toInt(r['id']), suffix: tr('copy_suffix'));
    final photo = await copyPhotoFile(r['photo_path'] as String?);
    if (photo != null) await AppDb.I.setPhoto(newId, photo);
    bumpData();
    if (mounted) toast(context, tr('product_copied'));
  }

  Future<void> _deleteProduct(Rec r) async {
    final recipe = toInt(r['kind']) == 1;
    final ok = await confirm(context,
        title: tr(recipe ? 'delete_recipe' : 'delete_product'),
        message: tr(recipe ? 'delete_recipe_msg' : 'delete_product_msg', [s(r['name'])]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(toInt(r['id']));
    await deleteFileQuiet(photo);
    bumpData();
    if (mounted) toast(context, tr('product_deleted'));
  }

  // ----------------------------------------------------------------- shizai

  Future<void> _editMaterial([Rec? m]) async {
    final name = TextEditingController(text: s(m?['name']));
    final romaji = TextEditingController(text: s(m?['romaji']));
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(m == null ? tr('new_material') : tr('edit_material')),
        content: SingleChildScrollView(
          child: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('material_name')),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? tr('required') : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: romaji,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('material_romaji')),
              ),
            ]),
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
          id: m == null ? null : toInt(m['id']),
          name: name.text,
          romaji: romaji.text);
      if (!mounted) {
        name.dispose();
        romaji.dispose();
        return;
      }
      if (err != null) {
        toast(context, trErr(err));
      } else {
        toast(context, tr('saved'));
        bumpData();
      }
    }
    name.dispose();
    romaji.dispose();
  }

  Future<void> _deleteMaterial(Rec m) async {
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
    }
  }

  Widget _productItem(int i) {
    final r = _rows[i];
    return ProductCard(
      row: r,
      onTap: () => _openDetail(toInt(r['id'])),
      handle: _filtering ? null : _handle(i),
      menu: rowMenu(
        onEdit: () => _editProduct(r),
        onCopy: () => _copyProduct(r),
        onDelete: () => _deleteProduct(r),
      ),
    );
  }

  Widget _materialItem(int i) {
    final m = _rows[i];
    return AppCard(
      onTap: () => _editMaterial(m),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(children: [
        if (!_filtering) _handle(i),
        Expanded(
          child: Text(s(m['name']),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 15, color: C.text)),
        ),
        IconButton(
          tooltip: tr('delete'),
          icon: Icon(Icons.delete_outline, color: C.danger),
          onPressed: () => _deleteMaterial(m),
        ),
      ]),
    );
  }

  Widget _list() {
    const pad = EdgeInsets.fromLTRB(16, 12, 16, 96);
    Widget item(int i) => Padding(
          key: ValueKey('${_mode}_${_rows[i]['id']}'),
          padding: const EdgeInsets.only(bottom: 10),
          child: _products ? _productItem(i) : _materialItem(i),
        );
    if (_filtering) {
      return ListView.builder(
        padding: pad,
        itemCount: _rows.length,
        itemBuilder: (_, i) => item(i),
      );
    }
    return ReorderableListView.builder(
      padding: pad,
      buildDefaultDragHandles: false,
      itemCount: _rows.length,
      onReorderItem: _reorder,
      itemBuilder: (_, i) => item(i),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('tab_products'))),
      floatingActionButton: FloatingActionButton(
        onPressed: _products ? _addProduct : () => _editMaterial(),
        tooltip: _mode == 0
            ? tr('new_product')
            : _mode == 1
                ? tr('new_recipe')
                : tr('new_material'),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(tr('filter_products'))),
                ButtonSegment(value: 1, label: Text(tr('filter_recipes'))),
                ButtonSegment(value: 2, label: Text(tr('filter_materials'))),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => _setMode(v.first),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: SearchField(
              controller: _search, hint: tr('search'), onChanged: _onSearch),
        ),
        Expanded(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
                  ? (_products
                      ? EmptyState(
                          _mode == 1
                              ? Icons.menu_book_outlined
                              : Icons.inventory_2_outlined,
                          _filtering
                              ? tr('not_found')
                              : tr(_mode == 1 ? 'no_recipes' : 'no_products'),
                          subtitle: _filtering
                              ? null
                              : tr(_mode == 1 ? 'no_recipes_hint' : 'no_products_hint'))
                      : EmptyState(
                          Icons.layers_outlined,
                          _filtering ? tr('not_found') : tr('materials_empty'),
                          subtitle: _filtering ? null : tr('materials_empty_hint')))
                  : _list(),
        ),
      ]),
    );
  }
}
