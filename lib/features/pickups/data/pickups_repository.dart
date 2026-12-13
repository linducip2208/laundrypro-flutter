import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/local_db.dart';

/// Repository pickup kurir (PH19): cache-first + status via outbox bila offline.
class PickupsRepository {
  PickupsRepository(this._api);

  final ApiClient _api;

  List<Map<String, dynamic>> _asList(dynamic res) {
    if (res is Map && res['data'] is List) {
      return (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (res is List) return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<List<Map<String, dynamic>>> list({bool refresh = true}) async {
    final cachedRows = await LocalDb.instance.all('pickups');
    final cached = cachedRows
        .map((r) => Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map))
        .toList();
    if (!refresh) return cached;
    try {
      final fresh = _asList(await _api.get('/pickups'));
      final db = await LocalDb.instance.db;
      await db.delete('cache_pickups');
      await LocalDb.instance.putAll(
          'pickups',
          fresh
              .map((o) => {
                    'id': (o['id'] as num?)?.toInt() ?? 0,
                    'status': o['status']?.toString(),
                    'payload': jsonEncode(o),
                  })
              .toList());
      return fresh;
    } on NetworkException {
      return cached;
    }
  }

  Future<void> updateStatus(int id, String to, {String? remarks}) async {
    final key = _api.newIdempotencyKey();
    try {
      await _api.post('/pickups/$id/status',
          body: {
            'to_status': to,
            if (remarks != null && remarks.isNotEmpty) 'notes': remarks,
          },
          idempotencyKey: key);
    } on NetworkException {
      await LocalDb.instance.enqueue(
        op: 'pickup.status',
        entity: 'pickup',
        entityLocalId: id.toString(),
        payload: jsonEncode({'pickupId': id, 'to': to, 'remarks': ?remarks}),
        idempotencyKey: key,
      );
      final db = await LocalDb.instance.db;
      final r = await db.query('cache_pickups', where: 'id = ?', whereArgs: [id], limit: 1);
      if (r.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(r.first['payload'] as String) as Map);
        m['status'] = to;
        await db.update('cache_pickups', {'status': to, 'payload': jsonEncode(m)},
            where: 'id = ?', whereArgs: [id]);
      }
    }
  }

  /// Download bytes bukti pickup (GET /pickups/{id}/proof, auth).
  Future<List<int>> proofBytes(int id) => _api.getBytes('/pickups/$id/proof');
}
