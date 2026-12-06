import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';
import 'search_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  int _products = 0, _recipes = 0, _materials = 0;
  List<Rec> _opened = [];
  String _name = '';

  @override
  void initState() {
    super.initState();
    dataVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    dataVersion.removeListener(_load);
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final c = await AppDb.I.counts();
    final o = await AppDb.I.recentOpened();
    String name = '';
    try {
      name = (await SharedPreferences.getInstance()).getString('user_name') ?? '';
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _products = c.products;
      _recipes = c.recipes;
      _materials = c.materials;
      _opened = o;
      _name = name;
    });
  }

  String get _greeting => greeting(_name);

  Future<void> _go(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => SearchPage(initialQuery: q)));
    _search.clear();
  }

  Future<void> _open(Rec r) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProductDetailPage(id: toInt(r['id']))));
    _load();
  }

  Widget _stat(IconData icon, String label, int value) => Expanded(
        child: AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: C.steel),
            const SizedBox(height: 10),
            Text('$value',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: C.fg)),
            Text(label, style: TextStyle(color: C.text2, fontSize: 13)),
          ]),
        ),
      );

  Widget _list(String title, List<Rec> rows, String empty) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(title),
        if (rows.isEmpty)
          AppCard(
              child: SizedBox(
                  width: double.infinity,
                  child: Text(empty, style: TextStyle(color: C.text2))))
        else
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ProductCard(row: r, onTap: () => _open(r), showKind: true),
            ),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Column(children: [
        // Header tetap di atas, tidak ikut bergeser saat daftar di-scroll.
        Container(
          width: double.infinity,
          color: C.header,
          padding: EdgeInsets.fromLTRB(
              20, MediaQuery.of(context).padding.top + 14, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset('assets/icon/icon.png', width: 72, height: 72),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text('キロクマップ',
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5)),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Text(_greeting,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 17)),
            const SizedBox(height: 12),
            RawAutocomplete<String>(
              textEditingController: _search,
              focusNode: _focus,
              optionsBuilder: (v) async {
                final q = v.text.trim();
                if (q.isEmpty) return const Iterable<String>.empty();
                return AppDb.I.suggestSearch(q);
              },
              onSelected: _go,
              fieldViewBuilder: (ctx, c, f, _) => SearchField(
                controller: c,
                focusNode: f,
                hint: tr('search'),
                onSubmitted: _go,
              ),
              optionsViewBuilder: (ctx, onSel, opts) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  color: C.card,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: 240,
                        maxWidth: MediaQuery.of(context).size.width - 40),
                    child: ListView(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      children: [
                        for (final o in opts)
                          ListTile(
                              dense: true,
                              leading: const Icon(Icons.search, size: 18),
                              title: Text(o),
                              onTap: () => onSel(o)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _stat(Icons.inventory_2_outlined, tr('stat_products'), _products),
                  const SizedBox(width: 8),
                  _stat(Icons.menu_book_outlined, tr('stat_recipes'), _recipes),
                  const SizedBox(width: 8),
                  _stat(Icons.layers_outlined, tr('stat_materials'), _materials),
                ]),
                _list(tr('recent_opened'), _opened, tr('recent_opened_empty')),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
