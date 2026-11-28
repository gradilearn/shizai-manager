import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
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

  Future<void> _add() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ProductFormPage()));
  }

  Future<void> _edit(Rec r) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductFormPage(productId: toInt(r['id']))));
  }

  Future<void> _open(Rec r) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductDetailPage(id: toInt(r['id']))));
  }

  Future<void> _delete(Rec r) async {
    final ok = await confirm(context,
        title: 'Hapus produk?',
        message:
            '"${s(r['name'])}" beserta daftar materialnya akan dihapus. Master Shizai tidak ikut terhapus.',
        ok: 'Hapus',
        danger: true);
    if (!ok) return;
    final photo = await AppDb.I.deleteProduct(toInt(r['id']));
    if (photo != null) {
      try {
        await File(photo).delete();
      } catch (_) {}
    }
    bumpData();
    if (mounted) toast(context, 'Produk dihapus');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produk')),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: 'Tambah produk',
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _search, hint: 'Cari produk', onChanged: _onSearch),
        ),
        Expanded(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
                  ? EmptyState(
                      Icons.inventory_2_outlined,
                      _search.text.isEmpty ? 'Belum ada produk' : 'Produk tidak ditemukan',
                      subtitle: _search.text.isEmpty
                          ? 'Ketuk tombol + untuk menambahkan produk pertama.'
                          : null)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final r = _rows[i];
                        return ProductCard(
                          row: r,
                          onTap: () => _open(r),
                          menu: PopupMenuButton<String>(
                            color: Colors.white,
                            surfaceTintColor: Colors.transparent,
                            onSelected: (v) => v == 'edit' ? _edit(r) : _delete(r),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Hapus',
                                      style: TextStyle(color: C.danger))),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
