import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite lokal (PH19): cache baca + outbox mutasi offline.
/// Repository adalah single source of truth; tabel ini hanya penyimpanan.
class LocalDb {
  LocalDb._();

  static final LocalDb instance = LocalDb._();
  Database? _db;

  /// Di-set oleh test ke file temp (menghindari path_provider).
  static String? testDbPath;

  Future<Database> get db async {
    final d = _db;
    if (d != null) return d;
    final path = testDbPath ?? p.join((await getApplicationDocumentsDirectory()).path, 'laundrypro.db');
    _db = await openDatabase(path, version: 1, onCreate: _create);
    return _db!;
  }

  Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cache_meta(key TEXT PRIMARY KEY, value TEXT, updated_at INTEGER)''');
    for (final t in ['orders', 'customers', 'services', 'outlets', 'pickups']) {
      await db.execute('''
        CREATE TABLE cache_$t(
          id INTEGER PRIMARY KEY,
          code TEXT,
          status TEXT,
          payload TEXT NOT NULL,
          updated_at INTEGER NOT NULL)''');
      await db.execute('CREATE INDEX idx_cache_${t}_updated ON cache_$t(updated_at)');
    }
    await db.execute('''
      CREATE TABLE outbox(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        op TEXT NOT NULL,
        entity TEXT NOT NULL,
        entity_local_id TEXT,
        payload TEXT NOT NULL,
        idempotency_key TEXT NOT NULL UNIQUE,
        status TEXT NOT NULL DEFAULT 'pending',
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL)''');
    await db.execute("CREATE INDEX idx_outbox_status ON outbox(status)");
  }

  // -- cache generik -------------------------------------------------------
  Future<void> putAll(String table, List<Map<String, dynamic>> rows) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = d.batch();
    for (final r in rows) {
      batch.insert(
        'cache_$table',
        {
          'id': r['id'],
          'code': r['code']?.toString(),
          'status': r['status']?.toString(),
          'payload': r['payload'].toString(),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await setMeta('cache_$table', now.toString());
  }

  Future<List<Map<String, Object?>>> all(String table, {String? status, String? search}) async {
    final d = await db;
    final where = <String>[];
    final args = <Object?>[];
    if (status != null) {
      where.add('status = ?');
      args.add(status);
    }
    if (search != null && search.isNotEmpty) {
      where.add('(code LIKE ? OR payload LIKE ?)');
      args.addAll(['%$search%', '%$search%']);
    }
    return d.query('cache_$table',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'updated_at DESC',
        limit: 500);
  }

  Future<String?> meta(String key) async {
    final d = await db;
    final r = await d.query('cache_meta', where: 'key = ?', whereArgs: [key], limit: 1);
    return r.isEmpty ? null : r.first['value']?.toString();
  }

  Future<void> setMeta(String key, String value) async {
    final d = await db;
    await d.insert(
      'cache_meta',
      {'key': key, 'value': value, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearTable(String table) async => (await db).delete('cache_$table');

  // -- outbox ---------------------------------------------------------------
  Future<int> enqueue({
    required String op,
    required String entity,
    String? entityLocalId,
    required String payload,
    required String idempotencyKey,
  }) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return d.insert('outbox', {
      'op': op,
      'entity': entity,
      'entity_local_id': entityLocalId,
      'payload': payload,
      'idempotency_key': idempotencyKey,
      'status': 'pending',
      'attempts': 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> pending({int limit = 20}) async {
    final d = await db;
    return d.query('outbox',
        where: "status IN ('pending','failed')", orderBy: 'created_at ASC', limit: limit);
  }

  Future<int> pendingCount() async {
    final d = await db;
    final r = await d.rawQuery("SELECT COUNT(*) c FROM outbox WHERE status IN ('pending','failed')");
    return (r.first['c'] as int?) ?? 0;
  }

  Future<void> markSyncing(int id) async {
    final d = await db;
    await d.update('outbox', {
      'status': 'syncing',
      'updated_at': DateTime.now().millisecondsSinceEpoch
    }, where: 'id = ?', whereArgs: [id]);
  }

  /// Kembalikan item 'syncing' yang menggantung (crash) ke 'pending'.
  Future<int> reclaimSyncing() async {
    final d = await db;
    return d.update(
      'outbox',
      {'status': 'pending', 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: "status = 'syncing'",
    );
  }

  Future<void> markDead(int id, String error) async {
    final d = await db;
    await d.rawUpdate(
      "UPDATE outbox SET status='dead', attempts=attempts+1, last_error=?, updated_at=? WHERE id=?",
      [error, DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> clearDead() async {
    final d = await db;
    await d.delete('outbox', where: "status = 'dead'");
  }

  Future<void> deleteById(int id) async {
    final d = await db;
    await d.delete('outbox', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markFailed(int id, String error) async {
    final d = await db;
    await d.rawUpdate(
      "UPDATE outbox SET status='failed', attempts=attempts+1, last_error=?, updated_at=? WHERE id=?",
      [error, DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> markSynced(int id) async {
    final d = await db;
    await d.delete('outbox', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
