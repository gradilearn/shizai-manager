import 'package:flutter/material.dart';

/// Satu bagian material pada sub produk (mis. CHOUMIEKI / SHIZAI).
/// Judul dan satuan bawaan bisa diubah pengguna dan tersimpan di database.
class CatInfo {
  const CatInfo(this.id, this.name, this.unit);
  final int id;
  final String name;
  final String unit;
  /// Semua list memakai ikon yang sama.
  IconData get icon => Icons.list_alt_outlined;
}

const List<String> kUnits = ['g', 'l', 'kg', 'lbr', 'pack'];

final ValueNotifier<List<CatInfo>> catsNotifier = ValueNotifier<List<CatInfo>>(
    const [CatInfo(2, 'CHOUMIEKI', 'kg'), CatInfo(1, 'SHIZAI', 'kg')]);

List<CatInfo> get cats => catsNotifier.value;

CatInfo catById(int id) =>
    cats.firstWhere((c) => c.id == id, orElse: () => cats.first);

/// Id list yang tidak dikenal (mis. sudah dihapus) dialihkan ke SHIZAI (id 1).
int normCat(Object? v) {
  final id = toInt(v);
  return cats.any((c) => c.id == id) ? id : 1;
}

String s(Object? v) => v == null ? '' : v.toString();
int toInt(Object? v) => v is num ? v.toInt() : int.tryParse(s(v)) ?? 0;
double toDbl(Object? v) =>
    v is num ? v.toDouble() : double.tryParse(s(v).replaceAll(',', '.')) ?? 0;

String fmtQty(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  var t = v.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');
  return t.replaceFirst(RegExp(r'\.$'), '');
}

/// Memecah teks "10 kg" menjadi (10, "kg"). Teks tanpa angka di depan
/// (mis. "secukupnya") disimpan utuh sebagai satuan dengan jumlah 0.
(double, String) parseAmount(String text) {
  final t = text.trim();
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(.*)$').firstMatch(t);
  if (m == null) return (0, t);
  return (double.parse(m.group(1)!.replaceAll(',', '.')), m.group(2)!.trim());
}

/// Satu baris bahan pada sebuah sub produk.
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
    this.gap = false,
  });

  int? materialId;
  int categoryId;
  String name;
  String code;
  double qty;
  String unit;
  String spec;
  String note;
  bool gap; // beri jarak di atas baris ini (pemisah bahan tambahan)

  factory ItemDraft.fromRow(Map<String, Object?> r) => ItemDraft(
        materialId: toInt(r['material_id']),
        categoryId: toInt(r['category_id']),
        name: s(r['name']),
        code: s(r['code']),
        qty: toDbl(r['quantity']),
        unit: s(r['unit']),
        spec: s(r['specification']),
        note: s(r['note']),
        gap: toInt(r['gap']) == 1,
      );

  String get qtyText {
    if (qty == 0) return unit;
    return '${fmtQty(qty)}${unit.isEmpty ? '' : ' $unit'}';
  }
}
