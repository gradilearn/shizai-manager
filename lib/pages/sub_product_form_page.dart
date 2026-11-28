import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form sub produk: nama (mis. rasa) dan bahan per bagian.
/// Baris bahan diisi langsung, bisa diseret untuk mengubah urutan.
class SubProductFormPage extends StatefulWidget {
  const SubProductFormPage({super.key, required this.productId, this.subId});
  final int productId;
  final int? subId;
  @override
  State<SubProductFormPage> createState() => _SubProductFormPageState();
}

class _SubProductFormPageState extends State<SubProductFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final Map<int, List<ItemDraft>> _rows = {1: [], 2: []};
  String _productName = '';
  ItemDraft? _focusItem;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  bool get _isEdit => widget.subId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final pr = await AppDb.I.getProduct(widget.productId);
    _productName = s(pr?['name']);
    if (_isEdit) {
      final sp = await AppDb.I.getSubProduct(widget.subId!);
      final items = await AppDb.I.getItems(widget.subId!);
      _name.text = s(sp?['name']);
      for (final r in items) {
        final d = ItemDraft.fromRow(r);
        d.categoryId = normCat(d.categoryId);
        _rows[d.categoryId]!.add(d);
      }
    }
    // Setiap bagian minimal punya satu baris kosong siap diisi.
    for (final id in [1, 2]) {
      if (_rows[id]!.isEmpty) _rows[id]!.add(ItemDraft(categoryId: id));
    }
    if (mounted) setState(() => _loading = false);
  }

  void _addRow(int catId) {
    final it = ItemDraft(categoryId: catId);
    setState(() {
      _rows[catId]!.add(it);
      _focusItem = it;
      _dirty = true;
    });
  }

  void _removeRow(int catId, ItemDraft it) {
    setState(() {
      final list = _rows[catId]!;
      list.remove(it);
      if (list.isEmpty) list.add(ItemDraft(categoryId: catId));
      _dirty = true;
    });
  }

  Future<void> _renameCat(CatInfo c) async {
    final ctrl = TextEditingController(text: c.name);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Ubah judul bagian'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'mis. Bahan, Material'),
          ),
          const SizedBox(height: 8),
          const Text('Judul ini berlaku untuk semua produk.',
              style: TextStyle(color: C.text2, fontSize: 13)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Simpan')),
        ],
      ),
    );
    ctrl.dispose();
    if (v != null && v.isNotEmpty) {
      await AppDb.I.updateCat(c.id, name: v);
      if (mounted) toast(context, 'Judul diperbarui');
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final items = <ItemDraft>[];
      for (final c in cats) {
        for (final it in _rows[c.id] ?? <ItemDraft>[]) {
          if (it.name.trim().isEmpty) continue; // baris kosong diabaikan
          if (it.unit.isEmpty && it.qty != 0) it.unit = c.unit;
          it.categoryId = c.id;
          items.add(it);
        }
      }
      final id = await AppDb.I.saveSubProduct(
        id: widget.subId,
        productId: widget.productId,
        name: _name.text.trim(),
        items: items,
      );
      bumpData();
      if (!mounted) return;
      toast(context, 'Sub produk berhasil disimpan');
      _dirty = false;
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, 'Gagal menyimpan: $e');
      }
    }
  }

  Widget _categoryCard(CatInfo c) {
    final list = _rows[c.id] ?? <ItemDraft>[];
    final unit = kUnits.contains(c.unit) ? c.unit : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(c.icon, color: C.navy),
            const SizedBox(width: 8),
            Flexible(
              child: Text(c.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: C.text, fontSize: 15)),
            ),
            IconButton(
              tooltip: 'Ubah judul',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: () => _renameCat(c),
            ),
            const Spacer(),
            const Text('Satuan', style: TextStyle(color: C.text2, fontSize: 12)),
            const SizedBox(width: 6),
            DropdownButton<String>(
              value: unit,
              hint: Text(c.unit),
              isDense: true,
              underline: const SizedBox.shrink(),
              items: [
                for (final u in kUnits)
                  DropdownMenuItem(
                      value: u,
                      child: Text(u,
                          style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
              onChanged: (v) {
                if (v != null) AppDb.I.updateCat(c.id, unit: v);
              },
            ),
            const SizedBox(width: 6),
          ]),
          const SizedBox(height: 4),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (o, n) {
              setState(() {
                final it = list.removeAt(o);
                list.insert(n, it);
                _dirty = true;
              });
            },
            children: [
              for (var i = 0; i < list.length; i++)
                _ItemRow(
                  key: ObjectKey(list[i]),
                  index: i,
                  item: list[i],
                  autofocus: identical(list[i], _focusItem),
                  onChanged: () => _dirty = true,
                  onRemove: () => _removeRow(c.id, list[i]),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              onPressed: () => _addRow(c.id),
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
              style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: C.soft,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final ok = await confirm(context,
            title: 'Buang perubahan?',
            message: 'Perubahan yang belum disimpan akan hilang.',
            ok: 'Buang',
            danger: true);
        if (ok) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Edit Sub Produk' : 'Sub Produk Baru'),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('SIMPAN'),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _form,
                onChanged: () => _dirty = true,
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                      16, 16, 16, 32 + MediaQuery.of(context).padding.bottom),
                  children: [
                    AppCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(_productName,
                                style: const TextStyle(color: C.text2, fontSize: 13)),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                  labelText: 'Nama sub produk (mis. rasa) *'),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Nama sub produk wajib diisi'
                                  : null,
                            ),
                          ]),
                    ),
                    const SizedBox(height: 14),
                    ValueListenableBuilder<List<CatInfo>>(
                      valueListenable: catsNotifier,
                      builder: (_, list, __) => Column(
                          children: [for (final c in list) _categoryCard(c)]),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check),
                      label: const Text('Simpan Sub Produk'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Satu baris bahan: gagang geser, nama (dengan saran dari semua bahan yang
/// pernah dipakai), jumlah, dan tombol hapus.
class _ItemRow extends StatefulWidget {
  const _ItemRow(
      {super.key,
      required this.index,
      required this.item,
      required this.onChanged,
      required this.onRemove,
      this.autofocus = false});
  final int index;
  final ItemDraft item;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final bool autofocus;

  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  final FocusNode _nameFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it.name);
    // Jika satuannya sama dengan satuan bagian, tampilkan angkanya saja.
    final same = it.unit == catById(it.categoryId).unit && it.qty != 0;
    _amount = TextEditingController(text: same ? fmtQty(it.qty) : it.qtyText);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _setAmount(String v) {
    final (q, u) = parseAmount(v);
    widget.item.qty = q;
    widget.item.unit = u;
    widget.onChanged();
  }

  static const _dense = InputDecoration(
      isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12));

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        ReorderableDragStartListener(
          index: widget.index,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Icon(Icons.drag_indicator, color: C.text2),
          ),
        ),
        Expanded(
          flex: 5,
          child: RawAutocomplete<String>(
            textEditingController: _name,
            focusNode: _nameFocus,
            optionsBuilder: (v) async {
              final q = v.text.trim();
              if (q.isEmpty) return const Iterable<String>.empty();
              final r = await AppDb.I.suggestMaterialNames(q);
              return r.where((n) => n != q);
            },
            onSelected: (v) {
              it.name = v;
              it.materialId = null;
              widget.onChanged();
            },
            fieldViewBuilder: (ctx, ctrl, focus, onSubmit) => TextField(
              controller: ctrl,
              focusNode: focus,
              autofocus: widget.autofocus,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: _dense.copyWith(hintText: 'Nama bahan'),
              onChanged: (v) {
                it.name = v;
                it.materialId = null;
                widget.onChanged();
              },
            ),
            optionsViewBuilder: (ctx, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: 200,
                      maxWidth: MediaQuery.of(ctx).size.width * 0.7),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (_, i) {
                      final o = options.elementAt(i);
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.layers_outlined, size: 18),
                        title: Text(o),
                        onTap: () => onSelected(o),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 4,
          child: ListenableBuilder(
            listenable: Listenable.merge([_amount, catsNotifier]),
            builder: (_, __) {
              // Jika hanya angka yang diketik, satuan bagian dipakai.
              final t = _amount.text.trim();
              final onlyNumber = t.isNotEmpty && !RegExp(r'[^\d.,\s]').hasMatch(t);
              return TextField(
                controller: _amount,
                textInputAction: TextInputAction.done,
                decoration: _dense.copyWith(
                  hintText: 'Jumlah',
                  suffixText: onlyNumber ? catById(it.categoryId).unit : null,
                ),
                onChanged: _setAmount,
              );
            },
          ),
        ),
        IconButton(
          tooltip: 'Hapus baris',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close, color: C.text2),
          onPressed: widget.onRemove,
        ),
      ]),
    );
  }
}