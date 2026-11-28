import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'product_detail_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onGoto});
  final void Function(int index, {String? query}) onGoto;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  int _products = 0, _materials = 0;
  List<Rec> _added = [], _opened = [];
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
    super.dispose();
  }

  Future<void> _load() async {
    final c = await AppDb.I.counts();
    final a = await AppDb.I.recentAdded();
    final o = await AppDb.I.recentOpened();
    String name = '';
    try {
      name = (await SharedPreferences.getInstance()).getString('user_name') ?? '';
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _products = c.products;
      _materials = c.materials;
      _added = a;
      _opened = o;
      _name = name;
    });
  }

  String get _greeting {
    final h = DateTime.now().hour;
    final t = h < 11
        ? 'Selamat pagi'
        : h < 15
            ? 'Selamat siang'
            : h < 18
                ? 'Selamat sore'
                : 'Selamat malam';
    return _name.isEmpty ? t : '$t, $_name';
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
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: C.navy)),
            Text(label, style: const TextStyle(color: C.text2, fontSize: 13)),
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
                  child: Text(empty, style: const TextStyle(color: C.text2))))
        else
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ProductCard(row: r, onTap: () => _open(r)),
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
          color: C.navy,
          padding: EdgeInsets.fromLTRB(
              20, MediaQuery.of(context).padding.top + 14, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: C.soft, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.inventory_2, color: C.navy),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('SHIZAI MANAGER',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5)),
              ),
            ]),
            const SizedBox(height: 12),
            Text(_greeting,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 17)),
            const SizedBox(height: 12),
            SearchField(
              controller: _search,
              hint: 'Cari shizai atau produk',
              onSubmitted: (q) {
                if (q.trim().isEmpty) return;
                FocusScope.of(context).unfocus();
                widget.onGoto(2, query: q.trim());
              },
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
                  _stat(Icons.inventory_2_outlined, 'Produk terdaftar', _products),
                  const SizedBox(width: 12),
                  _stat(Icons.layers_outlined, 'Jenis shizai', _materials),
                ]),
                _list('Terakhir ditambahkan', _added,
                    'Belum ada produk. Tambahkan dari tab Produk.'),
                _list('Terakhir dibuka', _opened, 'Belum ada produk yang dibuka.'),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
