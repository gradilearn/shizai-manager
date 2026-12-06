import 'dart:math' as math;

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
  Rec? _recipe; // resep yang dipakai produk ini
  List<Rec> _recipeItems = [];
  List<Rec> _users = []; // produk yang memakai resep ini
  bool _loaded = false;
  final _pc = PageController();
  int _pageNo = 0;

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
    _pc.dispose();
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
    Rec? recipe;
    var recipeItems = <Rec>[];
    var users = <Rec>[];
    if (toInt(pr['kind']) == 1) {
      users = await AppDb.I.productsOfRecipe(widget.id);
    } else if (pr['recipe_id'] != null) {
      recipe = await AppDb.I.getProduct(toInt(pr['recipe_id']));
      if (recipe != null) {
        recipeItems =
            await AppDb.I.getItems(await AppDb.I.subOf(toInt(recipe['id'])));
      }
    }
    if (!mounted) return;
    setState(() {
      _p = pr;
      _items = items;
      _recipe = recipe;
      _recipeItems = recipeItems;
      _users = users;
      _loaded = true;
    });
  }

  bool get _isRecipe => _p != null && toInt(_p!['kind']) == 1;

  List<Rec> _of(int catId, [List<Rec>? src]) => (src ?? _items)
      .where((e) => toInt(e['category_id']) == catId)
      .toList();

  String _shareText() {
    final b = StringBuffer(s(_p!['name']));
    final jp = s(_p!['japanese_name']);
    if (jp.isNotEmpty) b.write(' ($jp)');
    b.writeln();
    if (_recipe != null) b.writeln('${tr('recipe')}: ${s(_recipe!['name'])}');
    for (final c in cats) {
      final list = [..._of(c.id, _recipeItems), ..._of(c.id)];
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
        title: tr(_isRecipe ? 'delete_recipe' : 'delete_product'),
        message: tr(_isRecipe ? 'delete_recipe_msg' : 'delete_product_msg',
            [s(_p!['name'])]),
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
        title: Text(tr(_isRecipe ? 'recipe_detail' : 'product_detail')),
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
          : _flip(),
    );
  }

  /// Dua halaman (日本語 / Romaji) yang berputar seperti membalik kartu saat digeser.
  Widget _flip() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(tr(i == 0 ? 'page_jp' : 'page_romaji')),
                selected: _pageNo == i,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _pc.animateToPage(i,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOut),
              ),
            ),
        ]),
      ),
      Expanded(
        child: PageView.builder(
          controller: _pc,
          itemCount: 2,
          onPageChanged: (i) => setState(() => _pageNo = i),
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: _pc,
            builder: (_, child) {
              var v = 0.0;
              if (_pc.hasClients && _pc.position.haveDimensions) {
                v = (_pc.page ?? i.toDouble()) - i;
              } else {
                v = (_pageNo - i).toDouble();
              }
              final a = v.clamp(-1.0, 1.0) * math.pi / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(a),
                child: child,
              );
            },
            child: _page(i == 1),
          ),
        ),
      ),
    ]);
  }

  Widget _page(bool romaji) {
    final pr = _p!;
    return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    ProductPhoto(
                        path: pr['photo_path'] as String?,
                        size: 104,
                        recipe: _isRecipe),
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
                if (_recipe != null) ...[
                  AppCard(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                ProductDetailPage(id: toInt(_recipe!['id'])))),
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    child: Row(children: [
                      Icon(Icons.menu_book_outlined, color: C.fg),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('recipe_field'),
                                  style: TextStyle(color: C.text2, fontSize: 12)),
                              Text(s(_recipe!['name']),
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, color: C.text)),
                            ]),
                      ),
                      Icon(Icons.chevron_right, color: C.text2),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  for (final c in cats)
                    if (_of(c.id, _recipeItems).isNotEmpty)
                      _section(c, _of(c.id, _recipeItems), 'r', romaji),
                  if (_items.isNotEmpty) SectionTitle(tr('own_materials')),
                ],
                for (final c in cats)
                  if (_of(c.id).isNotEmpty) _section(c, _of(c.id), 'p', romaji),
                if (_recipe == null && cats.every((c) => _of(c.id).isEmpty))
                  AppCard(
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(tr('no_items'), style: TextStyle(color: C.text2)),
                    ),
                  ),
                if (_isRecipe && _users.isNotEmpty) ...[
                  SectionTitle(tr('used_by_products')),
                  for (final u in _users)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ProductCard(
                          row: u,
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ProductDetailPage(id: toInt(u['id']))))),
                    ),
                ],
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
            );
  }

  Widget _section(CatInfo c, List<Rec> list, String tag, bool romaji) {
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
            key: PageStorageKey('sec_${tag}_${romaji}_${c.id}'),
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
              for (final r in list) _itemRow(ItemDraft.fromRow(r), romaji ? s(r['romaji']) : ''),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemRow(ItemDraft d, String alt) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: C.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Text(alt.isNotEmpty ? alt : d.name,
              style: TextStyle(fontWeight: FontWeight.w600, color: C.text)),
        ),
        const SizedBox(width: 12),
        Text(d.qtyText,
            style: TextStyle(fontWeight: FontWeight.w700, color: C.fg)),
      ]),
    );
  }
}
