import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db.dart';
import '../files.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Form produk (induk). Bahan diisi per sub produk di halaman detail produk.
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

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final id = await AppDb.I.saveProduct(
        {
          'name': _name.text.trim(),
          'japanese_name': _jp.text.trim(),
          'description': _desc.text.trim(),
        },
        id: widget.productId,
        photoPath: _photo,
      );
      if (_oldPhoto != null && _oldPhoto != _photo) {
        await deleteFileQuiet(_oldPhoto);
      }
      bumpData();
      if (!mounted) return;
      toast(context, 'Produk berhasil disimpan');
      _dirty = false;
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, 'Gagal menyimpan: $e');
      }
    }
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
                    if (!_isEdit)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
                        child: Text(
                            'Setelah disimpan, tambahkan sub produk (misalnya rasa) beserta bahannya.',
                            style: TextStyle(color: C.text2, fontSize: 13)),
                      ),
                    const SizedBox(height: 20),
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
