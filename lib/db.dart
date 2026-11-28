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
const _subCols = ['name', 'sort_order', 'created_at'];
const _matCols = ['name', 'code', 'default_unit'];
const _pmCols = [
  'quantity',
  'unit',
  'specification',
  'note',
  'sort_order',
];
const _taskCols = [
  'task_date',
  'title',
  'label',
  'qty_text',
  'note',
  'done',
  'sort_order',
  'created_at',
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
      version: 3,
      onConfigure: (d) async {
        await d.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (d, v) async {
        await d.execute('''
CREATE TABLE categories(
  id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  default_unit TEXT NOT NULL DEFAULT 'kg'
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
        await _createV3Tables(d);
        await d.execute('''
CREATE TABLE product_materials(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  sub_product_id INTEGER REFERENCES sub_products(id) ON DELETE CASCADE,
  material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE RESTRICT,
  category_id INTEGER NOT NULL REFERENCES categories(id),
  quantity REAL NOT NULL DEFAULT 0,
  unit TEXT NOT NULL DEFAULT '',
  specification TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0
)''');
        await d.execute('CREATE INDEX idx_pm_product ON product_materials(product_id)');
        await d.execute('CREATE INDEX idx_pm_sub ON product_materials(sub_product_id)');
        await d.execute('CREATE INDEX idx_pm_material ON product_materials(material_id)');
        await d.execute('CREATE INDEX idx_mat_name ON materials(name COLLATE NOCASE)');
        await d.execute('CREATE INDEX idx_prod_name ON products(name COLLATE NOCASE)');
        await d.insert('categories', {
          'id': 2,
          'code': 'CHOUMIEKI',
          'name': 'CHOUMIEKI',
          'sort_order': 1,
          'default_unit': 'kg'
        });
        await d.insert('categories', {
          'id': 1,
          'code': 'SHIZAI',
          'name': 'SHIZAI',
          'sort_order': 2,
          'default_unit': 'kg'
        });
      },
      onUpgrade: (d, from, to) async {
        if (from < 2) {
          await d.update('categories', {'code': 'SHIZAI', 'name': 'SHIZAI'},
              where: 'id = 1');
          await d.update('categories', {'code': 'CHOUMIEKI', 'name': 'CHOUMIEKI'},
              where: 'id = 2');
          await d.execute(
              'UPDATE materials SET category_id = 1 WHERE category_id NOT IN (1, 2)');
          await d.execute(
              'UPDATE product_materials SET category_id = 1 WHERE category_id NOT IN (1, 2)');
          await d.delete('categories', where: 'id NOT IN (1, 2)');
        }
        if (from < 3) {
          await d.execute(
              "ALTER TABLE categories ADD COLUMN default_unit TEXT NOT NULL DEFAULT 'kg'");
          await d.update('categories', {'sort_order': 1}, where: 'id = 2');
          await d.update('categories', {'sort_order': 2}, where: 'id = 1');
          await _createV3Tables(d);
          await d.execute(
              'ALTER TABLE product_materials ADD COLUMN sub_product_id INTEGER REFERENCES sub_products(id) ON DELETE CASCADE');
          await d.execute('CREATE INDEX idx_pm_sub ON product_materials(sub_product_id)');
          // Setiap produk lama mendapat satu sub produk "Utama" yang memuat bahannya.
          await d.execute(
              "INSERT INTO sub_products(product_id, name, sort_order, created_at) "
              "SELECT id, 'Utama', 0, created_at FROM products");
          await d.execute('''
UPDATE product_materials SET sub_product_id =
  (SELECT sp.id FROM sub_products sp WHERE sp.product_id = product_materials.product_id LIMIT 1)''');
        }
      },
    );
  }

  Future<void> _createV3Tables(DatabaseExecutor d) async {
    await d.execute('''
CREATE TABLE sub_products(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)''');
    await d.execute('CREATE INDEX idx_sub_product ON sub_products(product_id)');
    await d.execute('''
CREATE TABLE tasks(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  task_date TEXT NOT NULL,
  title TEXT NOT NULL,
  sub_product_id INTEGER REFERENCES sub_products(id) ON DELETE SET NULL,
  label TEXT NOT NULL DEFAULT '',
  qty_text TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  done INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)''');
    await d.execute('CREATE INDEX idx_task_date ON tasks(task_date)');
  }

  // -------------------------------------------------------------- kategori

  Future<void> refreshCats() async {
    final d = await db;
    final r = await d.query('categories', orderBy: 'sort_order, id');
    catsNotifier.value = [
      for (final e in r)
        CatInfo(toInt(e['id']), s(e['name']),
            s(e['default_unit']).isEmpty ? 'kg' : s(e['default_unit'])),
    ];
  }

  Future<void> updateCat(int id, {String? name, String? unit}) async {
    final d = await db;
    final v = <String, Object?>{};
    if (name != null && name.trim().isNotEmpty) v['name'] = name.trim();
    if (unit != null) v['default_unit'] = unit;
    if (v.isEmpty) return;
    await d.update('categories', v, where: 'id = ?', whereArgs: [id]);
    await refreshCats();
  }

  // --------------------------------------------------------------- produk

  static const _subCount =
      '(SELECT COUNT(*) FROM sub_products sp WHERE sp.product_id = p.id) AS sub_count';

  Future<List<Rec>> listProducts(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT p.*, $_subCount FROM products p
WHERE p.name LIKE ?1 OR p.japanese_name LIKE ?1
   OR EXISTS (SELECT 1 FROM sub_products sp WHERE sp.product_id = p.id AND sp.name LIKE ?1)
ORDER BY p.name COLLATE NOCASE''', [like]);
  }

  Future<List<Rec>> recentAdded() async {
    final d = await db;
    return d.rawQuery(
        'SELECT p.*, $_subCount FROM products p ORDER BY p.created_at DESC, p.id DESC LIMIT 5');
  }

  Future<List<Rec>> recentOpened() async {
    final d = await db;
    return d.rawQuery('''
SELECT p.*, $_subCount FROM products p
WHERE p.last_opened_at IS NOT NULL ORDER BY p.last_opened_at DESC LIMIT 5''');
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

  Future<void> touchProduct(int id) async {
    final d = await db;
    await d.update('products',
        {'last_opened_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveProduct(Rec data, {int? id, String? photoPath}) async {
    final d = await db;
    final v = Rec.from(data);
    v['photo_path'] = photoPath;
    if (id == null) {
      v['created_at'] = DateTime.now().millisecondsSinceEpoch;
      return d.insert('products', v);
    }
    await d.update('products', v, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> setPhoto(int id, String? path) async {
    final d = await db;
    await d.update('products', {'photo_path': path},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Mengembalikan path foto (jika ada) agar file bisa dihapus.
  Future<String?> deleteProduct(int id) async {
    final d = await db;
    final r = await d.query('products',
        columns: ['photo_path'], where: 'id = ?', whereArgs: [id]);
    await d.delete('products', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : r.first['photo_path'] as String?;
  }

  Future<int> _cloneSub(DatabaseExecutor txn, int subId, int productId,
      String name, int order) async {
    final nid = await txn.insert('sub_products', {
      'product_id': productId,
      'name': name,
      'sort_order': order,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await txn.execute('''
INSERT INTO product_materials(product_id, sub_product_id, material_id, category_id,
  quantity, unit, specification, note, sort_order)
SELECT ?, ?, material_id, category_id, quantity, unit, specification, note, sort_order
FROM product_materials WHERE sub_product_id = ?''', [productId, nid, subId]);
    return nid;
  }

  /// Menyalin produk beserta seluruh sub produk dan bahannya. Foto tidak disalin di sini.
  Future<int> copyProduct(int id) async {
    final d = await db;
    return d.transaction<int>((txn) async {
      final r =
          (await txn.query('products', where: 'id = ?', whereArgs: [id])).first;
      final newId = await txn.insert('products', {
        'name': '${s(r['name'])} (salinan)',
        'code': s(r['code']),
        'japanese_name': s(r['japanese_name']),
        'category': s(r['category']),
        'description': s(r['description']),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      final subs = await txn.query('sub_products',
          where: 'product_id = ?', whereArgs: [id], orderBy: 'sort_order, id');
      for (final sp in subs) {
        await _cloneSub(txn, toInt(sp['id']), newId, s(sp['name']),
            toInt(sp['sort_order']));
      }
      return newId;
    });
  }

  // ------------------------------------------------------------ sub produk

  Future<List<Rec>> listSubProducts(int productId) async {
    final d = await db;
    return d.rawQuery('''
SELECT sp.*, (SELECT COUNT(*) FROM product_materials pm WHERE pm.sub_product_id = sp.id) AS item_count
FROM sub_products sp WHERE sp.product_id = ? ORDER BY sp.sort_order, sp.id''',
        [productId]);
  }

  Future<Rec?> getSubProduct(int id) async {
    final d = await db;
    final r = await d.rawQuery('''
SELECT sp.*, p.name AS product_name FROM sub_products sp
JOIN products p ON p.id = sp.product_id WHERE sp.id = ?''', [id]);
    return r.isEmpty ? null : r.first;
  }

  Future<List<Rec>> getItems(int subId) async {
    final d = await db;
    return d.rawQuery('''
SELECT pm.*, m.name AS name, m.code AS code
FROM product_materials pm JOIN materials m ON m.id = pm.material_id
WHERE pm.sub_product_id = ? ORDER BY pm.sort_order, pm.id''', [subId]);
  }

  Future<int> saveSubProduct(
      {int? id,
      required int productId,
      required String name,
      required List<ItemDraft> items}) async {
    final d = await db;
    return d.transaction<int>((txn) async {
      late int sid;
      if (id == null) {
        final next = Sqflite.firstIntValue(await txn.rawQuery(
                'SELECT COALESCE(MAX(sort_order), -1) + 1 FROM sub_products WHERE product_id = ?',
                [productId])) ??
            0;
        sid = await txn.insert('sub_products', {
          'product_id': productId,
          'name': name,
          'sort_order': next,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      } else {
        sid = id;
        await txn.update('sub_products', {'name': name},
            where: 'id = ?', whereArgs: [sid]);
        await txn.delete('product_materials',
            where: 'sub_product_id = ?', whereArgs: [sid]);
      }
      var n = 0;
      for (final it in items) {
        final mid = await _resolveMaterial(txn, it);
        await txn.insert('product_materials', {
          'product_id': productId,
          'sub_product_id': sid,
          'material_id': mid,
          'category_id': it.categoryId,
          'quantity': it.qty,
          'unit': it.unit,
          'specification': it.spec,
          'note': it.note,
          'sort_order': n++,
        });
      }
      return sid;
    });
  }

  Future<void> deleteSubProduct(int id) async {
    final d = await db;
    await d.delete('sub_products', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> copySubProduct(int id) async {
    final d = await db;
    return d.transaction<int>((txn) async {
      final r = (await txn.query('sub_products', where: 'id = ?', whereArgs: [id]))
          .first;
      final pid = toInt(r['product_id']);
      final next = Sqflite.firstIntValue(await txn.rawQuery(
              'SELECT COALESCE(MAX(sort_order), -1) + 1 FROM sub_products WHERE product_id = ?',
              [pid])) ??
          0;
      return _cloneSub(txn, id, pid, '${s(r['name'])} (salinan)', next);
    });
  }

  // ----------------------------------------------------------------- bahan

  /// Nama bahan disamakan tanpa melihat besar-kecil huruf, sehingga penulisan seragam.
  Future<int> _resolveMaterial(DatabaseExecutor txn, ItemDraft it) async {
    final name = it.name.trim();
    if (it.materialId != null) {
      final r = await txn
          .query('materials', where: 'id = ?', whereArgs: [it.materialId]);
      if (r.isNotEmpty && s(r.first['name']) == name) return it.materialId!;
    }
    final found = await txn.query('materials',
        where: 'LOWER(name) = LOWER(?)', whereArgs: [name], limit: 1);
    if (found.isNotEmpty) return toInt(found.first['id']);
    return txn.insert('materials',
        {'name': name, 'category_id': normCat(it.categoryId)});
  }

  /// Saran nama bahan dari semua bahan yang pernah dipakai di produk mana pun.
  Future<List<String>> suggestMaterialNames(String q) async {
    final d = await db;
    final t = q.trim();
    if (t.isEmpty) return [];
    final r = await d.rawQuery(
        'SELECT name FROM materials WHERE name LIKE ? ORDER BY name COLLATE NOCASE LIMIT 30',
        ['%$t%']);
    final names = r.map((e) => s(e['name'])).toList();
    final low = t.toLowerCase();
    names.sort((a, b) {
      final x = a.toLowerCase().startsWith(low) ? 0 : 1;
      final y = b.toLowerCase().startsWith(low) ? 0 : 1;
      return x != y ? x - y : a.toLowerCase().compareTo(b.toLowerCase());
    });
    return names.take(8).toList();
  }

  Future<List<Rec>> listMaterials(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT m.*, (SELECT COUNT(DISTINCT pm.product_id) FROM product_materials pm WHERE pm.material_id = m.id) AS used_by
FROM materials m WHERE m.name LIKE ?1 ORDER BY m.name COLLATE NOCASE''', [like]);
  }

  Future<String?> saveMaterial({int? id, required String name}) async {
    final d = await db;
    final dup = await d.query('materials',
        where: 'LOWER(name) = LOWER(?) AND id <> ?',
        whereArgs: [name.trim(), id ?? -1]);
    if (dup.isNotEmpty) return 'Bahan dengan nama itu sudah ada.';
    if (id == null) {
      await d.insert('materials', {'name': name.trim(), 'category_id': 1});
    } else {
      await d.update('materials', {'name': name.trim()},
          where: 'id = ?', whereArgs: [id]);
    }
    return null;
  }

  Future<String?> deleteMaterial(int id) async {
    final d = await db;
    final n = Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(DISTINCT product_id) FROM product_materials WHERE material_id = ?',
            [id])) ??
        0;
    if (n > 0) return 'Bahan masih dipakai oleh $n produk.';
    await d.delete('materials', where: 'id = ?', whereArgs: [id]);
    return null;
  }

  // ---------------------------------------------------------------- cari

  Future<List<Rec>> searchMaterials(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    final mats = await d.rawQuery(
        'SELECT * FROM materials WHERE name LIKE ? ORDER BY name COLLATE NOCASE LIMIT 50',
        [like]);
    final out = <Rec>[];
    for (final m in mats) {
      final usages = await d.rawQuery('''
SELECT pm.quantity, pm.unit, p.id AS product_id, p.name AS product_name,
       sp.id AS sub_id, sp.name AS sub_name
FROM product_materials pm
JOIN sub_products sp ON sp.id = pm.sub_product_id
JOIN products p ON p.id = sp.product_id
WHERE pm.material_id = ?
ORDER BY p.name COLLATE NOCASE, sp.name COLLATE NOCASE''', [m['id']]);
      out.add({...m, 'usages': usages});
    }
    return out;
  }

  Future<List<Rec>> searchSubProducts(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT sp.*, p.name AS product_name FROM sub_products sp
JOIN products p ON p.id = sp.product_id
WHERE sp.name LIKE ? ORDER BY p.name COLLATE NOCASE, sp.name COLLATE NOCASE LIMIT 50''',
        [like]);
  }

  /// Saran untuk kolom Cari di Home: bahan, produk, dan sub produk.
  Future<List<String>> suggestSearch(String q) async {
    final d = await db;
    final t = q.trim();
    if (t.isEmpty) return [];
    final r = await d.rawQuery('''
SELECT DISTINCT name FROM (
  SELECT name FROM materials UNION ALL
  SELECT name FROM products UNION ALL
  SELECT name FROM sub_products
) WHERE name LIKE ? LIMIT 40''', ['%$t%']);
    final names = r.map((e) => s(e['name'])).toList();
    final low = t.toLowerCase();
    names.sort((a, b) {
      final x = a.toLowerCase().startsWith(low) ? 0 : 1;
      final y = b.toLowerCase().startsWith(low) ? 0 : 1;
      return x != y ? x - y : a.toLowerCase().compareTo(b.toLowerCase());
    });
    return names.take(8).toList();
  }

  /// Daftar sub produk untuk dipilih di Jadwal.
  Future<List<Rec>> pickSubProducts(String q) async {
    final d = await db;
    final like = '%${q.trim()}%';
    return d.rawQuery('''
SELECT sp.id, sp.name, p.name AS product_name FROM sub_products sp
JOIN products p ON p.id = sp.product_id
WHERE p.name LIKE ?1 OR sp.name LIKE ?1
ORDER BY p.name COLLATE NOCASE, sp.name COLLATE NOCASE LIMIT 60''', [like]);
  }

  // --------------------------------------------------------------- jadwal

  Future<List<Rec>> listTasks(String date) async {
    final d = await db;
    return d.rawQuery('''
SELECT t.*, sp.name AS sp_name, p.name AS p_name
FROM tasks t
LEFT JOIN sub_products sp ON sp.id = t.sub_product_id
LEFT JOIN products p ON p.id = sp.product_id
WHERE t.task_date = ? ORDER BY t.sort_order, t.id''', [date]);
  }

  /// {tanggal: [total, selesai]} untuk rentang tanggal.
  Future<Map<String, List<int>>> taskStats(String from, String to) async {
    final d = await db;
    final r = await d.rawQuery('''
SELECT task_date, COUNT(*) AS total, SUM(done) AS done FROM tasks
WHERE task_date BETWEEN ? AND ? GROUP BY task_date''', [from, to]);
    return {
      for (final e in r)
        s(e['task_date']): [toInt(e['total']), toInt(e['done'])]
    };
  }

  Future<int> saveTask(Rec v, {int? id}) async {
    final d = await db;
    if (id == null) {
      final next = Sqflite.firstIntValue(await d.rawQuery(
              'SELECT COALESCE(MAX(sort_order), -1) + 1 FROM tasks WHERE task_date = ?',
              [v['task_date']])) ??
          0;
      return d.insert('tasks', {
        ...v,
        'sort_order': next,
        'done': 0,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    await d.update('tasks', v, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> setTaskDone(int id, bool done) async {
    final d = await db;
    await d.update('tasks', {'done': done ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteTask(int id) async {
    final d = await db;
    await d.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> copyTask(int id, String date) async {
    final d = await db;
    final r = await d.query('tasks', where: 'id = ?', whereArgs: [id]);
    if (r.isEmpty) return;
    final t = r.first;
    await saveTask({
      'task_date': date,
      'title': s(t['title']),
      'sub_product_id': t['sub_product_id'],
      'label': s(t['label']),
      'qty_text': s(t['qty_text']),
      'note': s(t['note']),
    });
  }

  // ------------------------------------------------------- backup/restore

  Future<Map<String, Object?>> exportAll() async {
    final d = await db;
    final products = (await d.query('products')).map((r) {
      final m = Rec.from(r);
      m.remove('photo_path'); // path lokal tidak berguna di perangkat lain
      return m;
    }).toList();
    return {
      'app': 'SHIZAI MANAGER',
      'version': 3,
      'exported_at': DateTime.now().toIso8601String(),
      'categories': await d.query('categories'),
      'products': products,
      'sub_products': await d.query('sub_products'),
      'materials': await d.query('materials'),
      'product_materials': await d.query('product_materials'),
      'tasks': await d.query('tasks'),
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
  /// Backup lama (tanpa sub produk) otomatis dibuatkan sub produk "Utama".
  Future<void> importAll(Map data, {required bool replace}) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final mats = (data['materials'] as List).cast<Map>();
    final prods = (data['products'] as List).cast<Map>();
    final items = (data['product_materials'] as List).cast<Map>();
    final tasks = data['tasks'] is List
        ? (data['tasks'] as List).cast<Map>()
        : <Map>[];
    final List<Map> subs = data['sub_products'] is List
        ? (data['sub_products'] as List).cast<Map>()
        : [
            for (final pr in prods)
              {
                'id': pr['id'],
                'product_id': pr['id'],
                'name': 'Utama',
                'sort_order': 0,
                'created_at': pr['created_at'] ?? now,
              }
          ];

    await d.transaction((txn) async {
      if (replace) {
        await txn.delete('tasks');
        await txn.delete('product_materials');
        await txn.delete('sub_products');
        await txn.delete('products');
        await txn.delete('materials');
        for (final m in mats) {
          await txn.insert('materials', {
            'id': m['id'],
            ..._pick(m, _matCols),
            'category_id': normCat(m['category_id']),
          });
        }
        for (final pr in prods) {
          await txn.insert('products',
              {'id': pr['id'], 'created_at': now, ..._pick(pr, _productCols)});
        }
        final subIds = <int>{};
        for (final sp in subs) {
          subIds.add(toInt(sp['id']));
          await txn.insert('sub_products', {
            'id': sp['id'],
            'product_id': sp['product_id'],
            'created_at': now,
            ..._pick(sp, _subCols),
          });
        }
        for (final it in items) {
          await txn.insert('product_materials', {
            'product_id': it['product_id'],
            'sub_product_id': it['sub_product_id'] ?? it['product_id'],
            'material_id': it['material_id'],
            ..._pick(it, _pmCols),
            'category_id': normCat(it['category_id']),
          });
        }
        for (final t in tasks) {
          final sid = subIds.contains(toInt(t['sub_product_id']))
              ? t['sub_product_id']
              : null;
          await txn.insert('tasks', {
            'id': t['id'],
            'created_at': now,
            ..._pick(t, _taskCols),
            'sub_product_id': sid,
          });
        }
        if (data['categories'] is List) {
          for (final c in (data['categories'] as List).cast<Map>()) {
            final id = toInt(c['id']);
            if (id != 1 && id != 2) continue;
            final v = <String, Object?>{};
            if (s(c['name']).isNotEmpty) v['name'] = s(c['name']);
            if (s(c['default_unit']).isNotEmpty) {
              v['default_unit'] = s(c['default_unit']);
            }
            if (v.isNotEmpty) {
              await txn.update('categories', v, where: 'id = ?', whereArgs: [id]);
            }
          }
        }
        return;
      }

      final matMap = <int, int>{};
      for (final m in mats) {
        final found = await txn.query('materials',
            where: 'LOWER(name) = LOWER(?)',
            whereArgs: [s(m['name'])],
            limit: 1);
        matMap[toInt(m['id'])] = found.isNotEmpty
            ? toInt(found.first['id'])
            : await txn.insert('materials', {
                ..._pick(m, _matCols),
                'category_id': normCat(m['category_id']),
              });
      }
      final prodMap = <int, int>{};
      for (final pr in prods) {
        prodMap[toInt(pr['id'])] = await txn.insert('products', {
          'created_at': now,
          ..._pick(pr, _productCols),
        });
      }
      final subMap = <int, int>{};
      for (final sp in subs) {
        final pid = prodMap[toInt(sp['product_id'])];
        if (pid == null) continue;
        subMap[toInt(sp['id'])] = await txn.insert('sub_products', {
          'product_id': pid,
          'created_at': now,
          ..._pick(sp, _subCols),
        });
      }
      for (final it in items) {
        final pid = prodMap[toInt(it['product_id'])];
        final sid = subMap[toInt(it['sub_product_id'] ?? it['product_id'])];
        final mid = matMap[toInt(it['material_id'])];
        if (pid == null || sid == null || mid == null) continue;
        await txn.insert('product_materials', {
          'product_id': pid,
          'sub_product_id': sid,
          'material_id': mid,
          ..._pick(it, _pmCols),
          'category_id': normCat(it['category_id']),
        });
      }
      for (final t in tasks) {
        await txn.insert('tasks', {
          'created_at': now,
          ..._pick(t, _taskCols),
          'sub_product_id': subMap[toInt(t['sub_product_id'])],
        });
      }
    });
    await refreshCats();
  }
}
