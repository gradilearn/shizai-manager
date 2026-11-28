import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<Rec> _mats = [], _prods = [];
  String _q = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    pendingSearch.addListener(_fromHome);
    dataVersion.addListener(_run);
  }

  @override
  void dispose() {
    pendingSearch.removeListener(_fromHome);
    dataVersion.removeListener(_run);
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _fromHome() {
    final q = pendingSearch.value;
    if (q.isEmpty) return;
    pendingSearch.value = '';
    _ctrl.text = q;
    _run();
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
        });
      }
      return;
    }
    setState(() => _busy = true);
    final m = await AppDb.I.searchMaterials(q);
    final p = await AppDb.I.searchProducts(q);
    if (!mounted || _ctrl.text.trim() != q) return;
    setState(() {
      _q = q;
      _mats = m;
      _prods = p;
      _busy = false;
    });
  }

  void _open(int id) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ProductDetailPage(id: id)));

  @override
  Widget build(BuildContext context) {
    final empty = _q.isNotEmpty && _mats.isEmpty && _prods.isEmpty && !_busy;
    return Scaffold(
      appBar: AppBar(title: const Text('Cari Shizai')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _ctrl,
              hint: 'Nama shizai atau nama produk',
              onChanged: _onChanged),
        ),
        Expanded(
          child: _q.isEmpty
              ? const EmptyState(Icons.manage_search,
                  'Cari shizai atau produk',
                  subtitle:
                      'Contoh: ketik "Soy Sauce" untuk melihat semua produk yang memakainya.')
              : empty
                  ? const EmptyState(Icons.search_off, 'Tidak ditemukan')
                  : ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        if (_mats.isNotEmpty) SectionTitle('Shizai (${_mats.length})'),
                        for (final m in _mats) _materialCard(m),
                        if (_prods.isNotEmpty) SectionTitle('Produk (${_prods.length})'),
                        for (final r in _prods)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ProductCard(
                                row: r, onTap: () => _open(toInt(r['id']))),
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
          Text(s(m['name']),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Tag(s(m['category_name']), icon: catById(toInt(m['category_id'])).icon),
            Tag('${usages.length} produk'),
          ]),
          const SizedBox(height: 8),
          if (usages.isEmpty)
            const Text('Belum dipakai oleh produk mana pun.',
                style: TextStyle(color: C.text2))
          else
            for (final u in usages)
              InkWell(
                onTap: () => _open(toInt(u['product_id'])),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: C.border))),
                  child: Row(children: [
                    Expanded(
                      child: Text(s(u['product_name']),
                          style: const TextStyle(fontWeight: FontWeight.w500)),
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
