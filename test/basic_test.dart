import 'package:flutter_test/flutter_test.dart';
import 'package:shizai_manager/backup.dart';
import 'package:shizai_manager/models.dart';

void main() {
  test('fmtQty', () {
    expect(fmtQty(10), '10');
    expect(fmtQty(0.5), '0.5');
    expect(fmtQty(1.25), '1.25');
  });

  test('ItemDraft.qtyText', () {
    expect(ItemDraft(categoryId: 1, qty: 10, unit: 'kg').qtyText, '10 kg');
    expect(ItemDraft(categoryId: 1, qty: 3).qtyText, '3');
  });

  test('Backup.parse menerima backup valid', () {
    final info = Backup.parse(
        '{"app":"SHIZAI MANAGER","version":1,"products":[{}],"materials":[{},{}],"product_materials":[]}');
    expect(info.products, 1);
    expect(info.materials, 2);
  });

  test('Backup.parse menolak file lain', () {
    expect(() => Backup.parse('bukan json'), throwsFormatException);
    expect(() => Backup.parse('{"foo":1}'), throwsFormatException);
  });
}
