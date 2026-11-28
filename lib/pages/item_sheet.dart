import 'dart:async';

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';

const _units = ['kg', 'gram', 'liter', 'ml', 'pcs', 'lembar', 'roll', 'pack', 'box'];

/// Bottom sheet tambah / edit satu material dalam produk.
/// Saat mengetik nama, daftar Master Shizai muncul sebagai saran.
Future<ItemDraft?> showItemSheet(BuildContext context,
    {required int categoryId, ItemDraft? existing}) {
  return showModalBottomSheet<ItemDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (_) => _ItemSheet(categoryId: categoryId, existing: existing),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.categoryId, this.existing});
  final int categoryId;
  final ItemDraft? existing;
  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _code, _qty, _unit, _spec, _note;
  int? _materialId;
  List<Rec> _suggest = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _materialId = e?.materialId;
    _name = TextEditingController(text: e?.name ?? '');
    _code = TextEditingController(text: e?.code ?? '');
    _qty = TextEditingController(text: e == null ? '' : fmtQty(e.qty));
    _unit = TextEditingController(text: e?.unit ?? '');
    _spec = TextEditingController(text: e?.spec ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _loadSuggest();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_name, _code, _qty, _unit, _spec, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSuggest() async {
    final r = await AppDb.I.suggestMaterials(_name.text, widget.categoryId);
    if (mounted) setState(() => _suggest = r);
  }

  bool get _exact => _suggest
      .any((m) => s(m['name']).toLowerCase() == _name.text.trim().toLowerCase());

  void _pick(Rec m) {
    setState(() {
      _materialId = toInt(m['id']);
      _name.text = s(m['name']);
      _code.text = s(m['code']);
      if (_unit.text.isEmpty) _unit.text = s(m['default_unit']);
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      ItemDraft(
        materialId: _materialId,
        categoryId: widget.categoryId,
        name: _name.text.trim(),
        code: _code.text.trim(),
        qty: toDbl(_qty.text),
        unit: _unit.text.trim(),
        spec: _spec.text.trim(),
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = catById(widget.categoryId);
    final typed = _name.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(cat.icon, color: C.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    widget.existing == null ? 'Tambah material' : 'Edit material',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700, color: C.text)),
              ),
            ]),
            Text(cat.name, style: const TextStyle(color: C.text2, fontSize: 13)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Nama material *', prefixIcon: Icon(Icons.search)),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama material wajib diisi' : null,
              onChanged: (v) {
                // Mengubah nama = lepas dari material master yang dipilih.
                _materialId = null;
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 150), _loadSuggest);
                setState(() {});
              },
            ),
            const SizedBox(height: 8),
            if (_suggest.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                    color: C.bg,
                    border: Border.all(color: C.border),
                    borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('MASTER SHIZAI',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: C.text2,
                              letterSpacing: 0.8)),
                    ),
                  ),
                  for (final m in _suggest)
                    ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                          toInt(m['id']) == _materialId
                              ? Icons.check_circle
                              : Icons.layers_outlined,
                          color: C.steel),
                      title: Text(s(m['name'])),
                      subtitle: s(m['code']).isEmpty ? null : Text(s(m['code'])),
                      onTap: () => _pick(m),
                    ),
                ]),
              ),
            if (typed && !_exact)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: const [
                  Icon(Icons.add_circle_outline, size: 16, color: C.steel),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text('Material baru — akan ditambahkan ke Master Shizai.',
                        style: TextStyle(color: C.text2, fontSize: 13)),
                  ),
                ]),
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Kode material'),
            ),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _qty,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Jumlah *'),
                  validator: (v) {
                    final t = (v ?? '').trim().replaceAll(',', '.');
                    if (t.isEmpty) return 'Wajib diisi';
                    if (double.tryParse(t) == null) return 'Angka tidak valid';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _unit,
                  decoration: const InputDecoration(labelText: 'Satuan'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 0, children: [
              for (final u in _units)
                ActionChip(
                  label: Text(u),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: C.soft,
                  side: BorderSide.none,
                  onPressed: () => setState(() => _unit.text = u),
                ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _spec,
              decoration: const InputDecoration(labelText: 'Spesifikasi'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Catatan'),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _save, child: const Text('Simpan material')),
          ]),
        ),
      ),
    );
  }
}
