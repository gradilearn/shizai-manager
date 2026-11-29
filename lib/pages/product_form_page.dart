import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db.dart';
import '../files.dart';
import '../l10n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form produk: foto + nama, lalu bahan per bagian (mis. CHOUMIEKI / SHIZAI)
/// dan catatan. Baris bahan bisa diseret untuk mengubah urutan.
class ProductFormPage extends StatefulWidget {
  const ProductFormPage({super.key, this.productId});
  final int? productId;
  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _jp = TextEditingController();
  final _desc = TextEditingController();
  final Map<int, List<ItemDraft>> _rows = {1: [], 2: []};
  String? _photo;
  String? _oldPhoto;
  ItemDraft? _focusItem;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  bool get _isEdit => widget.productId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [_name, _jp, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    if (_isEdit) {
      final pr = await AppDb.I.getProduct(widget.productId!);
      if (pr != null) {
        _name.text = s(pr['name']);
        _jp.text = s(pr['japanese_name']);
        _desc.text = s(pr['description']);
        _photo = pr['photo_path'] as String?;
        _oldPhoto = _photo;
      }
      final sid = await AppDb.I.subOf(widget.productId!);
      for (final r in await AppDb.I.getItems(sid)) {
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

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dest = p.join(dir.path,
          'product_${DateTime.now().millisecondsSinceEpoch}${p.extension(x.path)}');
      await File(x.path).copy(dest);
      setState(() {
        _photo = dest;
        _dirty = true;
      });
    } catch (_) {
      if (mounted) toast(context, tr('photo_err'));
    }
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
        title: Text(tr('rename_section')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: tr('section_hint')),
          ),
          const SizedBox(height: 8),
          Text(tr('section_note'), style: TextStyle(color: C.text2, fontSize: 13)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(tr('save'))),
        ],
      ),
    );
    ctrl.dispose();
    if (v != null && v.isNotEmpty) {
      await AppDb.I.updateCat(c.id, name: v);
      if (mounted) toast(context, tr('title_updated'));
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
      final id = await AppDb.I.saveProductFull(
        {
          'name': _name.text.trim(),
          'japanese_name': _jp.text.trim(),
          'description': _desc.text.trim(),
        },
        id: widget.productId,
        photoPath: _photo,
        items: items,
      );
      if (_oldPhoto != null &&
          _oldPhoto != _photo &&
          !await AppDb.I.photoShared(_oldPhoto!, id)) {
        await deleteFileQuiet(_oldPhoto);
      }
      bumpData();
      if (!mounted) return;
      toast(context, tr('saved'));
      _dirty = false;
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, tr('save_failed', ['$e']));
      }
    }
  }

  Widget _photoTile() {
    final has = _photo != null && File(_photo!).existsSync();
    return GestureDetector(
      onTap: _pickPhoto,
      child: Stack(clipBehavior: Clip.none, children: [
        has
            ? ProductPhoto(path: _photo, size: 92)
            : Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                    color: C.soft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.border)),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: C.fg),
                      const SizedBox(height: 4),
                      Text(tr('photo'),
                          style: TextStyle(color: C.fg, fontSize: 12)),
                    ]),
              ),
        if (has)
          Positioned(
            right: -8,
            top: -8,
            child: InkWell(
              onTap: () => setState(() {
                _photo = null;
                _dirty = true;
              }),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    color: C.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: C.border)),
                child: Icon(Icons.close, size: 16, color: C.text2),
              ),
            ),
          ),
      ]),
    );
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
            Icon(c.icon, color: C.fg),
            const SizedBox(width: 8),
            Flexible(
              child: Text(c.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: C.text, fontSize: 15)),
            ),
            IconButton(
              tooltip: tr('rename_section'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: () => _renameCat(c),
            ),
            const Spacer(),
            Text(tr('unit'), style: TextStyle(color: C.text2, fontSize: 12)),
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
              label: Text(tr('add')),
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
            title: tr('discard_title'),
            message: tr('discard_msg'),
            ok: tr('discard'),
            danger: true);
        if (ok) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? tr('edit_product') : tr('new_product')),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(tr('save').toUpperCase()),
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
                      child: Column(children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _photoTile(),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(children: [
                              TextFormField(
                                controller: _name,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                minLines: 1,
                                maxLines: 2,
                                decoration:
                                    InputDecoration(labelText: tr('product_name')),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? tr('name_required')
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _jp,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(labelText: tr('jp_name')),
                              ),
                            ]),
                          ),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    ValueListenableBuilder<List<CatInfo>>(
                      valueListenable: catsNotifier,
                      builder: (_, list, __) => Column(
                          children: [for (final c in list) _categoryCard(c)]),
                    ),
                    AppCard(
                      child: TextFormField(
                        controller: _desc,
                        minLines: 2,
                        maxLines: 6,
                        decoration: InputDecoration(labelText: tr('note')),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check),
                      label: Text(tr('save')),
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
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12));

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        ReorderableDragStartListener(
          index: widget.index,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
              decoration: _dense.copyWith(hintText: tr('material_name')),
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
                color: C.card,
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
                  hintText: tr('amount'),
                  suffixText: onlyNumber ? catById(it.categoryId).unit : null,
                ),
                onChanged: _setAmount,
              );
            },
          ),
        ),
        IconButton(
          tooltip: tr('remove_row'),
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.close, color: C.text2),
          onPressed: widget.onRemove,
        ),
      ]),
    );
  }
}
