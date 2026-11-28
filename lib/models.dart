import 'package:flutter/material.dart';

class Cat {
  const Cat(this.id, this.code, this.name, this.icon);
  final int id;
  final String code;
  final String name;
  final IconData icon;
}

const List<Cat> kCats = [
  Cat(1, 'SHIZAI', 'SHIZAI', Icons.inventory_2_outlined),
  Cat(2, 'CHOUMIEKI', 'CHOUMIEKI', Icons.water_drop_outlined),
];

/// Kategori lama (3 = FUZAI, 4 = YOUKI, dst.) digabung ke SHIZAI.
int normCat(Object? v) => toInt(v) == 2 ? 2 : 1;

/// Memecah teks "10 kg" menjadi (10, "kg"). Teks tanpa angka di depan
/// (mis. "secukupnya") disimpan utuh sebagai satuan dengan jumlah 0.
(double, String) parseAmount(String text) {
  final t = text.trim();
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(.*)$').firstMatch(t);
  if (m == null) return (0, t);
  return (double.parse(m.group(1)!.replaceAll(',', '.')), m.group(2)!.trim());
}

Cat catById(int id) =>
    kCats.firstWhere((c) => c.id == id, orElse: () => kCats.first);

String s(Object? v) => v == null ? '' : v.toString();
int toInt(Object? v) => v is num ? v.toInt() : int.tryParse(s(v)) ?? 0;
double toDbl(Object? v) =>
    v is num ? v.toDouble() : double.tryParse(s(v).replaceAll(',', '.')) ?? 0;

String fmtQty(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  var t = v.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');
  return t.replaceFirst(RegExp(r'\.$'), '');
}

/// Satu baris material pada sebuah produk (belum / sudah tersimpan).
class ItemDraft {
  ItemDraft({
    this.materialId,
    required this.categoryId,
    this.name = '',
    this.code = '',
    this.qty = 0,
    this.unit = '',
    this.spec = '',
    this.note = '',
  });

  int? materialId;
  int categoryId;
  String name;
  String code;
  double qty;
  String unit;
  String spec;
  String note;

  factory ItemDraft.fromRow(Map<String, Object?> r) => ItemDraft(
        materialId: toInt(r['material_id']),
        categoryId: toInt(r['category_id']),
        name: s(r['name']),
        code: s(r['code']),
        qty: toDbl(r['quantity']),
        unit: s(r['unit']),
        spec: s(r['specification']),
        note: s(r['note']),
      );

  String get qtyText {
    if (qty == 0) return unit;
    return '${fmtQty(qty)}${unit.isEmpty ? '' : ' $unit'}';
  }
}
