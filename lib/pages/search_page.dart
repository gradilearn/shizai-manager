import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';
import 'sub_product_detail_page.dart';

/// Hasil pencarian bahan, produk, dan sub produk. Dibuka dari kolom Cari di Home.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<Rec> _mats = [], _prods = [], _subs = [];
  String _q = '';

  @override
  void initState() {
    super.initState();
    _ctrl.text = widget.initialQuery;
    if (widget.initialQuery.isNotEmpty) _run();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _run);
  }

  Future<void> _run() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) {
      if (mounted) {
        setState(() {
          _q = '';
          _mats = [];
          _prods = [];
          _subs = [];
        });
      }
      return;
    }
    final m = await AppDb.I.searchMaterials(q);
    final p = await AppDb.I.listProducts(q);
    final sp = await AppDb.I.searchSubProducts(q);
    if (!mounted || _ctrl.text.trim() != q) return;
    setState(() {
      _q = q;
      _mats = m;
      _prods = p;
      _subs = sp;
    });
  }

  void _openProduct(int id) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ProductDetailPage(id: id)));

  void _openSub(int id) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => SubProductDetailPage(id: id)));

  @override
  Widget build(BuildContext context) {
    final empty = _q.isNotEmpty && _mats.isEmpty && _prods.isEmpty && _subs.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Cari')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _ctrl, hint: 'Cari bahan, produk, atau sub produk', onChanged: _onChanged),
        ),
        Expanded(
          child: _q.isEmpty
              ? const EmptyState(Icons.search, 'Cari bahan atau produk',
                  subtitle:
                      'Contoh: ketik "Soy Sauce" untuk melihat semua produk yang memakainya.')
              : empty
                  ? const EmptyState(Icons.search_off, 'Tidak ditemukan')
                  : ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        if (_mats.isNotEmpty) SectionTitle('Bahan (${_mats.length})'),
                        for (final m in _mats) _materialCard(m),
                        if (_prods.isNotEmpty) SectionTitle('Produk (${_prods.length})'),
                        for (final r in _prods)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ProductCard(
                                row: r, onTap: () => _openProduct(toInt(r['id']))),
                          ),
                        if (_subs.isNotEmpty)
                          SectionTitle('Sub produk (${_subs.length})'),
                        for (final sp in _subs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AppCard(
                              onTap: () => _openSub(toInt(sp['id'])),
                              child: Row(children: [
                                const Icon(Icons.layers_outlined, color: C.navy),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(s(sp['name']),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15)),
                                        Text(s(sp['product_name']),
                                            style: const TextStyle(
                                                color: C.text2, fontSize: 13)),
                                      ]),
                                ),
                                const Icon(Icons.chevron_right, color: C.text2),
                              ]),
                            ),
                          ),
                      ],
                    ),
        ),
      ]),
    );
  }

  Widget _materialCard(Rec m) {
    final usages = (m['usages'] as List).cast<Map>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(s(m['name']),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
            ),
            Tag('${usages.length} pemakaian'),
          ]),
          const SizedBox(height: 8),
          if (usages.isEmpty)
            const Text('Belum dipakai oleh sub produk mana pun.',
                style: TextStyle(color: C.text2))
          else
            for (final u in usages)
              InkWell(
                onTap: () => _openSub(toInt(u['sub_id'])),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: C.border))),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s(u['product_name']),
                                style: const TextStyle(fontWeight: FontWeight.w500)),
                            Text(s(u['sub_name']),
                                style: const TextStyle(color: C.text2, fontSize: 13)),
                          ]),
                    ),
                    Text(
                        '${fmtQty(toDbl(u['quantity']))}${s(u['unit']).isEmpty ? '' : ' ${s(u['unit'])}'}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: C.navy)),
                    const Icon(Icons.chevron_right, color: C.text2),
                  ]),
                ),
              ),
        ]),
      ),
    );
  }
}
