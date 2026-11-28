import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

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
  final _cat = TextEditingController();
  final _desc = TextEditingController();
  final List<ItemDraft> _items = [];
  List<String> _existingCats = [];
  ItemDraft? _focusItem;
  String? _photo;
  String? _oldPhoto;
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
    for (final c in [_name, _jp, _cat, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    _existingCats = await AppDb.I.productCategories();
    if (_isEdit) {
      final pr = await AppDb.I.getProduct(widget.productId!);
      final items = await AppDb.I.getItems(widget.productId!);
      if (pr != null) {
        _name.text = s(pr['name']);
        _jp.text = s(pr['japanese_name']);
        _cat.text = s(pr['category']);
        _desc.text = s(pr['description']);
        _photo = pr['photo_path'] as String?;
        _oldPhoto = _photo;
        for (final r in items) {
          final d = ItemDraft.fromRow(r);
          d.categoryId = normCat(d.categoryId);
          _items.add(d);
        }
      }
    }
    // Setiap kategori minimal punya satu baris kosong siap diisi.
    for (final c in kCats) {
      if (!_items.any((e) => e.categoryId == c.id)) {
        _items.add(ItemDraft(categoryId: c.id));
      }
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
      if (mounted) toast(context, 'Foto tidak dapat dimuat');
    }
  }

  void _addRow(int catId) {
    final it = ItemDraft(categoryId: catId);
    setState(() {
      _items.add(it);
      _focusItem = it;
      _dirty = true;
    });
  }

  void _removeRow(ItemDraft it) {
    setState(() {
      _items.remove(it);
      _dirty = true;
      if (!_items.any((e) => e.categoryId == it.categoryId)) {
        _items.add(ItemDraft(categoryId: it.categoryId));
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // Baris tanpa nama shizai diabaikan.
      final rows = _items.where((e) => e.name.trim().isNotEmpty).toList();
      await AppDb.I.saveProduct(
        {
          'name': _name.text.trim(),
          'japanese_name': _jp.text.trim(),
          'category': _cat.text.trim(),
          'description': _desc.text.trim(),
        },
        rows,
        id: widget.productId,
        photoPath: _photo,
      );
      if (_oldPhoto != null && _oldPhoto != _photo) {
        try {
          await File(_oldPhoto!).delete();
        } catch (_) {}
      }
      bumpData();
      if (!mounted) return;
      toast(context, 'Produk berhasil disimpan');
      _dirty = false;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, 'Gagal menyimpan: $e');
      }
    }
  }

  Widget _categoryCard(Cat c) {
    final list = _items.where((e) => e.categoryId == c.id).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(c.icon, color: C.navy),
            const SizedBox(width: 10),
            Expanded(
              child: Text(c.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: C.text, fontSize: 15)),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 10, bottom: 4, right: 48),
            child: Row(children: [
              Expanded(
                  flex: 5,
                  child: Text('Nama shizai',
                      style: TextStyle(color: C.text2, fontSize: 12))),
              SizedBox(width: 8),
              Expanded(
                  flex: 3,
                  child: Text('Jumlah + satuan',
                      style: TextStyle(color: C.text2, fontSize: 12))),
            ]),
          ),
          for (final it in list)
            _ItemRow(
              key: ObjectKey(it),
              item: it,
              autofocus: identical(it, _focusItem),
              onChanged: () => _dirty = true,
              onRemove: () => _removeRow(it),
            ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              onPressed: () => _addRow(c.id),
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
              style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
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
          title: Text(_isEdit ? 'Edit Produk' : 'Produk Baru'),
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
                            const Text('Informasi Produk',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: C.text)),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              decoration:
                                  const InputDecoration(labelText: 'Nama produk *'),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Nama produk wajib diisi'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _jp,
                              textInputAction: TextInputAction.next,
                              decoration:
                                  const InputDecoration(labelText: 'Nama Jepang'),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _cat,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              decoration:
                                  const InputDecoration(labelText: 'Kategori'),
                            ),
                            if (_existingCats.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(spacing: 6, children: [
                                for (final c in _existingCats)
                                  ActionChip(
                                    label: Text(c),
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: C.soft,
                                    side: BorderSide.none,
                                    onPressed: () => setState(() {
                                      _cat.text = c;
                                      _dirty = true;
                                    }),
                                  ),
                              ]),
                            ],
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _desc,
                              minLines: 2,
                              maxLines: 4,
                              decoration:
                                  const InputDecoration(labelText: 'Deskripsi'),
                            ),
                            const SizedBox(height: 14),
                            Row(children: [
                              if (_photo != null && File(_photo!).existsSync())
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(File(_photo!),
                                      width: 64, height: 64, fit: BoxFit.cover),
                                )
                              else
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                      color: C.soft,
                                      borderRadius: BorderRadius.circular(10)),
                                  child: const Icon(Icons.image_outlined),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickPhoto,
                                  icon: const Icon(Icons.photo_library_outlined),
                                  label: Text(
                                      _photo == null ? 'Foto (opsional)' : 'Ganti foto',
                                      overflow: TextOverflow.ellipsis),
                                ),
                              ),
                              if (_photo != null)
                                IconButton(
                                  tooltip: 'Hapus foto',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() {
                                    _photo = null;
                                    _dirty = true;
                                  }),
                                ),
                            ]),
                          ]),
                    ),
                    const SectionTitle('Kebutuhan Material'),
                    for (final c in kCats) _categoryCard(c),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check),
                      label: const Text('Simpan Produk'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Satu baris: nama shizai (kiri, dengan saran dari Master Shizai) dan
/// jumlah + satuan yang diketik bersama (kanan), mis. "10 kg".
class _ItemRow extends StatefulWidget {
  const _ItemRow(
      {super.key,
      required this.item,
      required this.onChanged,
      required this.onRemove,
      this.autofocus = false});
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
    _name = TextEditingController(text: widget.item.name);
    _amount = TextEditingController(text: widget.item.qtyText);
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

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          flex: 5,
          child: RawAutocomplete<String>(
            textEditingController: _name,
            focusNode: _nameFocus,
            optionsBuilder: (v) async {
              final q = v.text.trim();
              if (q.isEmpty) return const Iterable<String>.empty();
              final r = await AppDb.I.suggestMaterials(q, it.categoryId);
              return r
                  .map((m) => s(m['name']))
                  .where((n) => n.toLowerCase() != q.toLowerCase());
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
              decoration: const InputDecoration(
                  hintText: 'cth: Salt', isDense: true),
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
          flex: 3,
          child: TextField(
            controller: _amount,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: '10 kg', isDense: true),
            onChanged: _setAmount,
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
