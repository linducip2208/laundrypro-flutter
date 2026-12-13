import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/local_db.dart';

/// Repository order (PH19): cache-first untuk baca, outbox untuk tulis offline.
class OrdersRepository {
  OrdersRepository(this._api);

  final ApiClient _api;
  int _tempSeq = -1;

  List<Map<String, dynamic>> _asList(dynamic res) {
    if (res is Map && res['data'] is List) {
      return (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (res is List) return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<List<Map<String, dynamic>>> list({String? status, String? search, bool refresh = true}) async {
    List<Map<String, dynamic>> rows;
    final cached = await LocalDb.instance.all('orders', status: status);
    final fromCache =
        cached.map((r) => Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map)).toList();
    if (!refresh) {
      rows = fromCache;
    } else {
      try {
        final res = await _api.get('/orders', query: {
          if (status != null) 'status': status,
          'per_page': '50',
        });
        final fresh = _asList(res);
        final db = await LocalDb.instance.db;
        // Jangan hapus order temp offline (id negatif) — hanya hapus data server (id > 0).
        await db.delete('cache_orders', where: 'id > 0');
        await LocalDb.instance.putAll(
            'orders',
            fresh
                .map((o) => {
                      'id': (o['id'] as num?)?.toInt() ?? 0,
                      'code': o['order_no']?.toString(),
                      'status': o['status']?.toString(),
                      'payload': jsonEncode(o),
                    })
                .toList());
        // Gabung temp offline yang masih pending agar tidak hilang dari list.
        final temps = fromCache.where((o) => (o['pendingSync'] == true)).toList();
        rows = [...temps, ...fresh];
      } on NetworkException {
        rows = fromCache; // offline → data tersimpan
      }
    }
    if (search != null && search.isNotEmpty) {
      final q = search.toLowerCase();
      rows = rows.where((o) {
        final hay = '${o['order_no'] ?? ''} ${o['customer'] is Map ? o['customer']['name'] ?? '' : ''}'.toLowerCase();
        return hay.contains(q);
      }).toList();
    }
    return rows;
  }

  Future<Map<String, dynamic>> detail(int id) async {
    try {
      final res = await _api.get('/orders/$id');
      final data = res is Map && res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : Map<String, dynamic>.from(res as Map);
      final db = await LocalDb.instance.db;
      await db.insert(
        'cache_orders',
        {
          'id': id,
          'code': data['order_no']?.toString(),
          'status': data['status']?.toString(),
          'payload': jsonEncode(data),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return data;
    } on NetworkException {
      final db = await LocalDb.instance.db;
      final r = await db.query('cache_orders', where: 'id = ?', whereArgs: [id], limit: 1);
      if (r.isEmpty) rethrow;
      return Map<String, dynamic>.from(jsonDecode(r.first['payload'] as String) as Map);
    }
  }

  /// Buat order. Online → POST langsung; offline → simpan temp + outbox.
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final key = _api.newIdempotencyKey();
    try {
      final res = await _api.post('/orders', body: body, idempotencyKey: key);
      final data = res is Map && res['data'] is Map
          ? Map<String, dynamic>.from(res['data'] as Map)
          : Map<String, dynamic>.from(res as Map);
      return {...data, 'pendingSync': false};
    } on NetworkException {
      final tempId = _tempSeq--;
      final temp = {...body, 'id': tempId, 'order_no': 'OFFLINE-$tempId', 'status': 'received', 'pendingSync': true};
      final db = await LocalDb.instance.db;
      await db.insert('cache_orders', {
        'id': tempId,
        'code': temp['order_no'] as String,
        'status': 'received',
        'payload': jsonEncode(temp),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      });
      await LocalDb.instance.enqueue(
        op: 'order.create',
        entity: 'order',
        entityLocalId: tempId.toString(),
        payload: jsonEncode({'body': body}),
        idempotencyKey: key,
      );
      return temp;
    }
  }

  Future<void> updateStatus(int id, String to, {String? remarks}) async {
    final key = _api.newIdempotencyKey();
    try {
      await _api.post('/orders/$id/status',
          body: {'to_status': to, if (remarks != null) 'remarks': remarks}, idempotencyKey: key);
    } on NetworkException {
      await LocalDb.instance.enqueue(
        op: 'order.status',
        entity: 'order',
        entityLocalId: id.toString(),
        payload: jsonEncode({'orderId': id, 'to': to, 'remarks': remarks}),
        idempotencyKey: key,
      );
      // Optimistik: update cache lokal
      final db = await LocalDb.instance.db;
      final r = await db.query('cache_orders', where: 'id = ?', whereArgs: [id], limit: 1);
      if (r.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(r.first['payload'] as String) as Map);
        m['status'] = to;
        await db.update('cache_orders', {'status': to, 'payload': jsonEncode(m)},
            where: 'id = ?', whereArgs: [id]);
      }
    }
  }

  Future<void> cancel(int id, {String? remarks}) => updateStatus(id, 'cancelled', remarks: remarks);

  Future<List<Map<String, dynamic>>> payments(int orderId) async {
    final res = await _api.get('/orders/$orderId/payments');
    return _asList(res);
  }

  Future<void> recordPayment(int orderId, Map<String, dynamic> body) async {
    final key = _api.newIdempotencyKey();
    try {
      await _api.post('/orders/$orderId/payments', body: body, idempotencyKey: key);
    } on NetworkException {
      await LocalDb.instance.enqueue(
        op: 'payment.create',
        entity: 'payment',
        entityLocalId: orderId.toString(),
        payload: jsonEncode({'orderId': orderId, 'body': body}),
        idempotencyKey: key,
      );
    }
  }
}
