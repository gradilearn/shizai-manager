import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';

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
  List<Rec> _mats = [], _prods = [], _recipes = [];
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
          _recipes = [];
        });
      }
      return;
    }
    final m = await AppDb.I.searchMaterials(q);
    final all = await AppDb.I.listProducts(q);
    if (!mounted || _ctrl.text.trim() != q) return;
    setState(() {
      _q = q;
      _mats = m;
      _prods = all.where((r) => toInt(r['kind']) == 0).toList();
      _recipes = all.where((r) => toInt(r['kind']) == 1).toList();
    });
  }

  void _openProduct(int id) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ProductDetailPage(id: id)));

  @override
  Widget build(BuildContext context) {
    final empty = _q.isNotEmpty &&
        _mats.isEmpty &&
        _prods.isEmpty &&
        _recipes.isEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(tr('search'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: SearchField(
              controller: _ctrl, hint: tr('search_hint'), onChanged: _onChanged),
        ),
        Expanded(
          child: _q.isEmpty
              ? EmptyState(Icons.search, tr('search_empty'),
                  subtitle: tr('search_empty_hint'))
              : empty
                  ? EmptyState(Icons.search_off, tr('not_found'))
                  : ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        if (_mats.isNotEmpty) SectionTitle(tr('materials_n', ['${_mats.length}'])),
                        for (final m in _mats) _materialCard(m),
                        if (_prods.isNotEmpty) SectionTitle(tr('products_n', ['${_prods.length}'])),
                        for (final r in _prods)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ProductCard(
                                row: r, onTap: () => _openProduct(toInt(r['id']))),
                          ),
                        if (_recipes.isNotEmpty) SectionTitle(tr('recipes_n', ['${_recipes.length}'])),
                        for (final r in _recipes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ProductCard(
                                row: r, onTap: () => _openProduct(toInt(r['id']))),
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
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
            ),
            Tag(tr('n_uses', ['${usages.length}'])),
          ]),
          const SizedBox(height: 8),
          if (usages.isEmpty)
            Text(tr('unused'), style: TextStyle(color: C.text2))
          else
            for (final u in usages)
              InkWell(
                onTap: () => _openProduct(toInt(u['product_id'])),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: C.border))),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s(u['product_name']),
                                style: TextStyle(
                                    fontWeight: FontWeight.w500, color: C.text)),
                            if (toInt(u['kind']) == 1)
                              Text(tr('recipe'),
                                  style: TextStyle(color: C.text2, fontSize: 12))
                            else if (s(u['via']).isNotEmpty)
                              Text(tr('via_recipe', [s(u['via'])]),
                                  style: TextStyle(color: C.text2, fontSize: 12)),
                          ]),
                    ),
                    Text(
                        '${fmtQty(toDbl(u['quantity']))}${s(u['unit']).isEmpty ? '' : ' ${s(u['unit'])}'}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: C.fg)),
                    Icon(Icons.chevron_right, color: C.text2),
                  ]),
                ),
              ),
        ]),
      ),
    );
  }
}
