import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

typedef Rec = Map<String, Object?>;

const _productCols = [
  'name',
  'code',
  'japanese_name',
  'category',
  'description',
  'created_at',
  'last_opened_at',
];

class AppDb {
  AppDb._();
  static final AppDb I = AppDb._();
  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'shizai_manager.db');
    return openDatabase(
      path,
      version: 2,
      onConfigure: (d) async {
        await d.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (d, v) async {
        await d.execute('''
CREATE TABLE categories(
  id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0
)''');
        await d.execute('''
CREATE TABLE products(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  code TEXT NOT NULL DEFAULT '',
  japanese_name TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT '',
  description TEXT NOT NULL DEFAULT '',
  photo_path TEXT,
  created_at INTEGER NOT NULL,
  last_opened_at INTEGER
)''');
        await d.execute('''
CREATE TABLE materials(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  code TEXT NOT NULL DEFAULT '',
  category_id INTEGER NOT NULL REFERENCES categories(id),
  default_unit TEXT NOT NULL DEFAULT ''
)''');
        await d.execute('''
CREATE TABLE product_materials(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE RESTRICT,
  category_id INTEGER NOT NULL REFERENCES categories(id),
  quantity REAL NOT NULL DEFAULT 0,
  unit TEXT NOT NULL DEFAULT '',
  specification TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0
)''');
        await d.execute('CREATE INDEX idx_pm_product ON product_materials(product_id)');
        await d.execute('CREATE INDEX idx_pm_material ON product_materials(material_id)');
        await d.execute('CREATE INDEX idx_mat_name ON materials(name COLLATE NOCASE)');
        await d.execute('CREATE INDEX idx_prod_name ON products(name COLLATE NOCASE)');
        for (final c in kCats) {
          await d.insert('categories',
              {'id': c.id, 'code': c.code, 'name': c.name, 'sort_order': c.id});
        }
      },
      onUpgrade: (d, from, to) async {
        if (from < 2) {
          // 4 kategori lama -> SHIZAI & CHOUMIEKI. AJITSUKE menjadi CHOUMIEKI,
          // GENRYOU / FUZAI / YOUKI digabung ke SHIZAI.
          await d.update('categories',
              {'code': 'SHIZAI', 'name': 'SHIZAI'}, where: 'id = 1');
          await d.update('categories',
              {'code': 'CHOUMIEKI', 'name': 'CHOUMIEKI'}, where: 'id = 2');
          await d.execute(
              'UPDATE materials SET category_id = 1 WHERE category_id NOT IN (1, 2)');
          await d.execute(
              'UPDATE product_materials SET category_id = 1 WHERE category_id NOT IN (1, 2)');
          await d.delete('categories', where: 'id NOT IN (1, 2)');
        }
      },
    );
  }

  // ---------------------------------------------------------------- products

  Future<List<Rec>> listProducts(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT p.*, (SELECT COUNT(*) FROM product_materials pm WHERE pm.product_id = p.id) AS material_count
FROM products p
WHERE p.name LIKE ?1 OR p.japanese_name LIKE ?1 OR p.category LIKE ?1
ORDER BY p.name COLLATE NOCASE
''', [like]);
  }

  Future<List<Rec>> recentAdded() async {
    final d = await db;
    return d.rawQuery('''
SELECT p.*, (SELECT COUNT(*) FROM product_materials pm WHERE pm.product_id = p.id) AS material_count
FROM products p ORDER BY p.created_at DESC, p.id DESC LIMIT 5''');
  }

  Future<List<Rec>> recentOpened() async {
    final d = await db;
    return d.rawQuery('''
SELECT p.*, (SELECT COUNT(*) FROM product_materials pm WHERE pm.product_id = p.id) AS material_count
FROM products p WHERE p.last_opened_at IS NOT NULL
ORDER BY p.last_opened_at DESC LIMIT 5''');
  }

  Future<({int products, int materials})> counts() async {
    final d = await db;
    final a = Sqflite.firstIntValue(
            await d.rawQuery('SELECT COUNT(*) FROM products')) ??
        0;
    final b = Sqflite.firstIntValue(
            await d.rawQuery('SELECT COUNT(*) FROM materials')) ??
        0;
    return (products: a, materials: b);
  }

  Future<Rec?> getProduct(int id) async {
    final d = await db;
    final r = await d.query('products', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  Future<List<Rec>> getItems(int productId) async {
    final d = await db;
    return d.rawQuery('''
SELECT pm.*, m.name AS name, m.code AS code
FROM product_materials pm JOIN materials m ON m.id = pm.material_id
WHERE pm.product_id = ?
ORDER BY pm.category_id, pm.sort_order, pm.id''', [productId]);
  }

  Future<void> touchProduct(int id) async {
    final d = await db;
    await d.update('products',
        {'last_opened_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<List<String>> productCategories() async {
    final d = await db;
    final r = await d.rawQuery(
        "SELECT DISTINCT category FROM products WHERE category <> '' ORDER BY category COLLATE NOCASE LIMIT 10");
    return r.map((e) => s(e['category'])).toList();
  }

  Future<int> saveProduct(Rec data, List<ItemDraft> items,
      {int? id, String? photoPath}) async {
    final d = await db;
    final values = Rec.from(data);
    values['photo_path'] = photoPath;
    return d.transaction<int>((txn) async {
      late int pid;
      if (id == null) {
        values['created_at'] = DateTime.now().millisecondsSinceEpoch;
        pid = await txn.insert('products', values);
      } else {
        await txn.update('products', values, where: 'id = ?', whereArgs: [id]);
        pid = id;
        await txn.delete('product_materials',
            where: 'product_id = ?', whereArgs: [pid]);
      }
      var n = 0;
      for (final it in items) {
        final mid = await _resolveMaterial(txn, it);
        await txn.insert('product_materials', {
          'product_id': pid,
          'material_id': mid,
          'category_id': it.categoryId,
          'quantity': it.qty,
          'unit': it.unit,
          'specification': it.spec,
          'note': it.note,
          'sort_order': n++,
        });
      }
      return pid;
    });
  }

  /// Mengembalikan path foto (jika ada) agar file bisa dihapus.
  Future<String?> deleteProduct(int id) async {
    final d = await db;
    final r = await d.query('products',
        columns: ['photo_path'], where: 'id = ?', whereArgs: [id]);
    await d.delete('products', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : r.first['photo_path'] as String?;
  }

  // --------------------------------------------------------------- materials

  Future<int> _resolveMaterial(DatabaseExecutor txn, ItemDraft it) async {
    final name = it.name.trim();
    if (it.materialId != null) {
      final r = await txn
          .query('materials', where: 'id = ?', whereArgs: [it.materialId]);
      if (r.isNotEmpty &&
          s(r.first['name']) == name &&
          toInt(r.first['category_id']) == it.categoryId) {
        return it.materialId!;
      }
    }
    final found = await txn.query('materials',
        where: 'LOWER(name) = LOWER(?) AND category_id = ?',
        whereArgs: [name, it.categoryId],
        limit: 1);
    if (found.isNotEmpty) return toInt(found.first['id']);
    return txn.insert(
        'materials', {'name': name, 'category_id': it.categoryId});
  }

  Future<List<Rec>> suggestMaterials(String q, int categoryId) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT * FROM materials
WHERE category_id = ?1 AND name LIKE ?2
ORDER BY name COLLATE NOCASE LIMIT 8''', [categoryId, like]);
  }

  Future<List<Rec>> listMaterials(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT m.*, (SELECT COUNT(DISTINCT pm.product_id) FROM product_materials pm WHERE pm.material_id = m.id) AS used_by
FROM materials m
WHERE m.name LIKE ?1
ORDER BY m.category_id, m.name COLLATE NOCASE''', [like]);
  }

  Future<String?> saveMaterial(
      {int? id, required String name, required int categoryId}) async {
    final d = await db;
    final dup = await d.query('materials',
        where: 'LOWER(name) = LOWER(?) AND category_id = ? AND id <> ?',
        whereArgs: [name.trim(), categoryId, id ?? -1]);
    if (dup.isNotEmpty) return 'Shizai dengan nama itu sudah ada di kategori ini.';
    final v = {'name': name.trim(), 'category_id': categoryId};
    if (id == null) {
      await d.insert('materials', v);
    } else {
      await d.update('materials', v, where: 'id = ?', whereArgs: [id]);
    }
    return null;
  }

  /// Mengembalikan pesan error jika material masih dipakai.
  Future<String?> deleteMaterial(int id) async {
    final d = await db;
    final n = Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(DISTINCT product_id) FROM product_materials WHERE material_id = ?',
            [id])) ??
        0;
    if (n > 0) return 'Material masih dipakai oleh $n produk.';
    await d.delete('materials', where: 'id = ?', whereArgs: [id]);
    return null;
  }

  // ------------------------------------------------------------------ search

  Future<List<Rec>> searchMaterials(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    final mats = await d.rawQuery('''
SELECT m.*, c.name AS category_name FROM materials m
JOIN categories c ON c.id = m.category_id
WHERE m.name LIKE ?1
ORDER BY m.name COLLATE NOCASE LIMIT 50''', [like]);
    final out = <Rec>[];
    for (final m in mats) {
      final usages = await d.rawQuery('''
SELECT pm.quantity, pm.unit, p.id AS product_id, p.name AS product_name
FROM product_materials pm JOIN products p ON p.id = pm.product_id
WHERE pm.material_id = ? ORDER BY p.name COLLATE NOCASE''', [m['id']]);
      out.add({...m, 'usages': usages});
    }
    return out;
  }

  Future<List<Rec>> searchProducts(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT p.*, (SELECT COUNT(*) FROM product_materials pm WHERE pm.product_id = p.id) AS material_count
FROM products p WHERE p.name LIKE ?1 OR p.japanese_name LIKE ?1
ORDER BY p.name COLLATE NOCASE LIMIT 50''', [like]);
  }

  // ------------------------------------------------------------ backup/restore

  Future<Map<String, Object?>> exportAll() async {
    final d = await db;
    final products = (await d.query('products')).map((r) {
      final m = Rec.from(r);
      m.remove('photo_path'); // path lokal tidak berguna di perangkat lain
      return m;
    }).toList();
    return {
      'app': 'SHIZAI MANAGER',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'categories': await d.query('categories'),
      'products': products,
      'materials': await d.query('materials'),
      'product_materials': await d.query('product_materials'),
    };
  }

  Rec _pick(Map m, List<String> cols) {
    final r = <String, Object?>{};
    for (final c in cols) {
      if (m.containsKey(c)) r[c] = m[c] as Object?;
    }
    return r;
  }

  /// replace = true  -> hapus data lama lalu isi dari backup (satu transaksi).
  /// replace = false -> gabungkan: data lama tetap, data backup ditambahkan.
  Future<void> importAll(Map data, {required bool replace}) async {
    final d = await db;
    final mats = (data['materials'] as List).cast<Map>();
    final prods = (data['products'] as List).cast<Map>();
    final items = (data['product_materials'] as List).cast<Map>();
    const matCols = ['name', 'code', 'category_id', 'default_unit'];
    const pmCols = [
      'category_id',
      'quantity',
      'unit',
      'specification',
      'note',
      'sort_order'
    ];

    await d.transaction((txn) async {
      if (replace) {
        await txn.delete('product_materials');
        await txn.delete('products');
        await txn.delete('materials');
        for (final m in mats) {
          await txn.insert('materials', {
            'id': m['id'],
            ..._pick(m, matCols),
            'category_id': normCat(m['category_id'])
          });
        }
        for (final pr in prods) {
          await txn.insert(
              'products', {'id': pr['id'], ..._pick(pr, _productCols)});
        }
        for (final it in items) {
          await txn.insert('product_materials', {
            'product_id': it['product_id'],
            'material_id': it['material_id'],
            ..._pick(it, pmCols),
            'category_id': normCat(it['category_id']),
          });
        }
        return;
      }
      final matMap = <int, int>{};
      for (final m in mats) {
        final cat = normCat(m['category_id']);
        final found = await txn.query('materials',
            where: 'LOWER(name) = LOWER(?) AND category_id = ?',
            whereArgs: [s(m['name']), cat],
            limit: 1);
        matMap[toInt(m['id'])] = found.isNotEmpty
            ? toInt(found.first['id'])
            : await txn.insert(
                'materials', {..._pick(m, matCols), 'category_id': cat});
      }
      final prodMap = <int, int>{};
      for (final pr in prods) {
        prodMap[toInt(pr['id'])] =
            await txn.insert('products', _pick(pr, _productCols));
      }
      for (final it in items) {
        final pid = prodMap[toInt(it['product_id'])];
        final mid = matMap[toInt(it['material_id'])];
        if (pid == null || mid == null) continue;
        await txn.insert('product_materials', {
          'product_id': pid,
          'material_id': mid,
          ..._pick(it, pmCols),
          'category_id': normCat(it['category_id'])
        });
      }
    });
  }
}
