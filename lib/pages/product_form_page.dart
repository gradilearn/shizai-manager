import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  const ProductFormPage({super.key, this.productId, this.kind = 0});
  final int? productId;
  final int kind; // 0 = produk, 1 = resep (dipakai saat membuat baru)
  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _jp = TextEditingController();
  final _desc = TextEditingController();
  final Map<int, List<ItemDraft>> _rows = {};
  final Map<ItemDraft, FocusNode> _nameNodes = {};
  final Map<ItemDraft, FocusNode> _amountNodes = {};
  String? _photo;
  String? _oldPhoto;
  ItemDraft? _focusItem;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  late int _kind = widget.kind;
  int? _recipeId;
  String _recipeName = '';
  List<Rec> _recipeItems = []; // pratinjau isi resep (hanya baca)

  bool get _isEdit => widget.productId != null;
  bool get _isRecipe => _kind == 1;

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
    for (final n in [..._nameNodes.values, ..._amountNodes.values]) {
      n.dispose();
    }
    super.dispose();
  }

  FocusNode _node(Map<ItemDraft, FocusNode> m, ItemDraft d) =>
      m.putIfAbsent(d, FocusNode.new);

  List<ItemDraft> _listOf(int catId) =>
      _rows.putIfAbsent(catId, () => [ItemDraft(categoryId: catId)]);

  Future<void> _init() async {
    await AppDb.I.refreshCats();
    for (final c in cats) {
      _rows[c.id] = [];
    }
    if (_isEdit) {
      final pr = await AppDb.I.getProduct(widget.productId!);
      if (pr != null) {
        _name.text = s(pr['name']);
        _jp.text = s(pr['japanese_name']);
        _desc.text = s(pr['description']);
        _photo = pr['photo_path'] as String?;
        _oldPhoto = _photo;
        _kind = toInt(pr['kind']);
        if (pr['recipe_id'] != null) _recipeId = toInt(pr['recipe_id']);
      }
      final sid = await AppDb.I.subOf(widget.productId!);
      for (final r in await AppDb.I.getItems(sid)) {
        final d = ItemDraft.fromRow(r);
        d.categoryId = normCat(d.categoryId);
        _listOf(d.categoryId);
        if (_rows[d.categoryId]!.length == 1 &&
            _rows[d.categoryId]!.first.name.isEmpty &&
            _rows[d.categoryId]!.first.qty == 0) {
          _rows[d.categoryId]!.clear();
        }
        _rows[d.categoryId]!.add(d);
      }
    }
    if (_recipeId != null) {
      final r = await AppDb.I.getProduct(_recipeId!);
      if (r == null) {
        _recipeId = null;
      } else {
        _recipeName = s(r['name']);
        _recipeItems =
            await AppDb.I.getItems(await AppDb.I.subOf(toInt(r['id'])));
      }
    }
    // Setiap bagian minimal punya satu baris kosong siap diisi.
    for (final c in cats) {
      if (_rows[c.id]!.isEmpty) _rows[c.id]!.add(ItemDraft(categoryId: c.id));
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
      _listOf(catId).add(it);
      _focusItem = it;
      _dirty = true;
    });
  }

  void _removeRow(int catId, ItemDraft it) {
    setState(() {
      final list = _listOf(catId);
      list.remove(it);
      if (list.isEmpty) list.add(ItemDraft(categoryId: catId));
      _dirty = true;
    });
  }

  /// Enter di kolom jumlah: pindah ke bahan di bawahnya, atau tambah baris baru.
  void _next(int catId, ItemDraft it) {
    final list = _listOf(catId);
    final i = list.indexOf(it);
    if (i >= 0 && i + 1 < list.length) {
      _node(_nameNodes, list[i + 1]).requestFocus();
    } else if (it.name.trim().isNotEmpty) {
      _addRow(catId);
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _addSection() async {
    final ctrl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('add_section')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: tr('section_hint')),
          onSubmitted: (x) => Navigator.pop(ctx, x.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(tr('add'))),
        ],
      ),
    );
    ctrl.dispose();
    if (v == null || v.isEmpty) return;
    final id = await AppDb.I.addCat(v);
    if (mounted) setState(() => _dirty = true);
    _listOf(id);
  }

  Future<void> _deleteSection(CatInfo c) async {
    final ok = await confirm(context,
        title: tr('delete_section'),
        message: tr('delete_section_msg', [c.name]),
        ok: tr('delete'),
        danger: true);
    if (!ok) return;
    final err = await AppDb.I.deleteCat(c.id);
    if (!mounted) return;
    if (err != null) {
      toast(context, trErr(err));
    } else {
      setState(() => _rows.remove(c.id));
    }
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
          'kind': _kind,
          'recipe_id': _isRecipe ? null : _recipeId,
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

  Future<void> _pickRecipe() async {
    final list = await AppDb.I.listProducts('', kind: 1);
    if (!mounted) return;
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('pick_recipe')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 0),
            child: Text(tr('no_recipe'), style: TextStyle(color: C.text2)),
          ),
          for (final r in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, toInt(r['id'])),
              child: Text(s(r['name']),
                  style: TextStyle(
                      fontWeight: toInt(r['id']) == _recipeId
                          ? FontWeight.w800
                          : FontWeight.w500)),
            ),
        ],
      ),
    );
    if (res == null) return;
    final items = res == 0
        ? <Rec>[]
        : await AppDb.I.getItems(await AppDb.I.subOf(res));
    if (!mounted) return;
    setState(() {
      _dirty = true;
      _recipeItems = items;
      if (res == 0) {
        _recipeId = null;
        _recipeName = '';
      } else {
        _recipeId = res;
        _recipeName =
            s(list.firstWhere((r) => toInt(r['id']) == res)['name']);
      }
    });
  }

  /// Bagian yang tampil di form: produk hanya menampilkan SHIZAI (atau bagian
  /// lama yang sudah berisi); resep menampilkan semua bagian.
  bool _showCat(CatInfo c) {
    if (_isRecipe || c.id == 1) return true;
    return (_rows[c.id] ?? const <ItemDraft>[])
        .any((d) => d.name.trim().isNotEmpty);
  }

  /// Isi resep yang dipilih, ditampilkan langsung di bawah pilihan resep.
  Widget _recipePreview() {
    final blocks = <Widget>[];
    for (final c in cats) {
      final rows = _recipeItems
          .where((e) => normCat(e['category_id']) == c.id)
          .toList();
      if (rows.isEmpty) continue;
      blocks.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(c.icon, color: C.fg, size: 20),
              const SizedBox(width: 8),
              Text(c.name,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: C.text, fontSize: 14)),
            ]),
            const SizedBox(height: 6),
            for (final r in rows) ...[
              if (toInt(r['gap']) == 1) const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration:
                    BoxDecoration(border: Border(top: BorderSide(color: C.border))),
                child: Row(children: [
                  Expanded(
                    child: Text(ItemDraft.fromRow(r).name,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: C.text)),
                  ),
                  Text(ItemDraft.fromRow(r).qtyText,
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: C.fg)),
                ]),
              ),
            ],
          ]),
        ),
      ));
    }
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks);
  }

  Widget _recipeTile() => AppCard(
        onTap: _pickRecipe,
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          Icon(Icons.menu_book_outlined, color: C.fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('recipe_field'),
                  style: TextStyle(color: C.text2, fontSize: 12)),
              Text(_recipeId == null ? tr('no_recipe') : _recipeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _recipeId == null ? C.text2 : C.text)),
            ]),
          ),
          Icon(Icons.chevron_right, color: C.text2),
        ]),
      );

  Widget _categoryCard(CatInfo c) {
    final list = _listOf(c.id);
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
            if (c.id > 2)
              IconButton(
                tooltip: tr('delete_section'),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.delete_outline, size: 18, color: C.danger),
                onPressed: () => _deleteSection(c),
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
                if (v == null) return;
                setState(() {
                  for (final d in list) {
                    if (d.qty != 0) d.unit = v;
                  }
                  _dirty = true;
                });
                AppDb.I.updateCat(c.id, unit: v);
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
                  nameFocus: _node(_nameNodes, list[i]),
                  amountFocus: _node(_amountNodes, list[i]),
                  onNext: () => _next(c.id, list[i]),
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
          title: Text(_isRecipe
              ? (_isEdit ? tr('edit_recipe') : tr('new_recipe'))
              : (_isEdit ? tr('edit_product') : tr('new_product'))),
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
                                    InputDecoration(
                                    labelText: tr(_isRecipe ? 'recipe_name' : 'product_name')),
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
                    if (!_isRecipe) ...[
                      _recipeTile(),
                      const SizedBox(height: 10),
                      if (_recipeId != null) _recipePreview(),
                      const SizedBox(height: 4),
                    ],
                    ValueListenableBuilder<List<CatInfo>>(
                      valueListenable: catsNotifier,
                      builder: (_, list, __) => Column(
                          children: [
                            for (final c in list)
                              if (_showCat(c)) _categoryCard(c)
                          ]),
                    ),
                    if (_isRecipe) ...[
                      OutlinedButton.icon(
                        onPressed: _addSection,
                        icon: const Icon(Icons.add),
                        label: Text(tr('add_section')),
                      ),
                      const SizedBox(height: 12),
                    ],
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
      required this.nameFocus,
      required this.amountFocus,
      required this.onNext,
      required this.onChanged,
      required this.onRemove,
      this.autofocus = false});
  final int index;
  final ItemDraft item;
  final FocusNode nameFocus;
  final FocusNode amountFocus;
  final VoidCallback onNext;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final bool autofocus;

  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  late final TextEditingController _name;
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it.name);
    _amount = TextEditingController(text: it.qty != 0 ? fmtQty(it.qty) : '');
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _setAmount(String v) {
    widget.item.qty = double.tryParse(v.trim().replaceAll(',', '.')) ?? 0;
    widget.onChanged();
  }

  static const _dense = InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12));

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return Padding(
      padding: EdgeInsets.only(top: it.gap ? 14 : 0, bottom: 8),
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
            focusNode: widget.nameFocus,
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
              onEditingComplete: () {},
              onSubmitted: (_) {
                onSubmit();
                widget.amountFocus.requestFocus();
              },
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
            listenable: catsNotifier,
            builder: (_, __) => TextField(
              controller: _amount,
              focusNode: widget.amountFocus,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              textInputAction: TextInputAction.next,
              onEditingComplete: () {},
              onSubmitted: (_) => widget.onNext(),
              decoration: _dense.copyWith(
                hintText: tr('amount'),
                suffixText: it.unit.isEmpty ? catById(it.categoryId).unit : it.unit,
              ),
              onChanged: _setAmount,
            ),
          ),
        ),
        IconButton(
          tooltip: tr('gap_row'),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 40),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.vertical_align_top,
              size: 20, color: it.gap ? C.fg : C.text2.withValues(alpha: 0.5)),
          onPressed: () {
            setState(() => it.gap = !it.gap);
            widget.onChanged();
          },
        ),
        IconButton(
          tooltip: tr('remove_row'),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 40),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.close, color: C.text2),
          onPressed: widget.onRemove,
        ),
      ]),
    );
  }
}
