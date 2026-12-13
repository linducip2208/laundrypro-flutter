import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../storage/local_db.dart';

/// Outbox sync engine (PH20): mutasi offline antri di SQLite lalu didorong
/// saat online — manual, otomatis (konektivitas), dan saat app resume.
/// Server idempoten via Idempotency-Key → retry tidak menggandakan data.
class SyncEngine extends ChangeNotifier {
  SyncEngine(this._api);

  final ApiClient _api;
  bool _syncing = false;
  int _pending = 0;
  String? _lastError;

  bool get syncing => _syncing;
  int get pending => _pending;
  String? get lastError => _lastError;

  Future<void> refreshPending() async {
    _pending = await LocalDb.instance.pendingCount();
    notifyListeners();
  }

  /// Dorong semua item pending. Backoff eksponensial per attempts (max 5 menit).
  Future<void> sync() async {
    if (_syncing) return;
    _syncing = true;
    _lastError = null;
    notifyListeners();
    try {
      // Reclaim item yang stuck 'syncing' (mis. crash saat sync) → pending.
      await LocalDb.instance.reclaimSyncing();
      final items = await LocalDb.instance.pending(limit: 20);
      for (final item in items) {
        final id = item['id'] as int;
        final attempts = (item['attempts'] as int?) ?? 0;
        final updatedAt = (item['updated_at'] as int?) ?? 0;
        final waitMs = _delayMs(attempts);
        if (DateTime.now().millisecondsSinceEpoch - updatedAt < waitMs) continue;
        await LocalDb.instance.markSyncing(id);
        try {
          await _push(item);
          await LocalDb.instance.markSynced(id);
        } on ApiException catch (e) {
          // 4xx permanen (validasi/otorisasi, kecuali 429) → dead, jangan retry selamanya.
          if (e.statusCode >= 400 && e.statusCode < 500 && e.statusCode != 429) {
            await LocalDb.instance.markDead(id, e.message);
          } else {
            await LocalDb.instance.markFailed(id, e.message);
          }
          _lastError = e.message;
        } on NetworkException catch (e) {
          await LocalDb.instance.markFailed(id, e.message);
          _lastError = e.message;
          break; // offline — hentikan batch
        }
      }
    } finally {
      await refreshPending();
      _syncing = false;
      notifyListeners();
    }
  }

  int _delayMs(int attempts) {
    if (attempts <= 0) return 0;
    var ms = 5000 * (1 << (attempts - 1));
    if (ms > 300000) ms = 300000;
    return ms;
  }

  Future<void> _push(Map<String, Object?> item) async {
    final op = item['op'] as String;
    final payload = jsonDecode(item['payload'] as String) as Map<String, dynamic>;
    final key = item['idempotency_key'] as String;
    switch (op) {
      case 'order.create':
        final res = await _api.post('/orders', body: payload['body'], idempotencyKey: key);
        await _replaceTempOrder(item, res);
      case 'order.status':
        await _api.post('/orders/${payload['orderId']}/status',
            body: {'to_status': payload['to'], if (payload['remarks'] != null) 'remarks': payload['remarks']},
            idempotencyKey: key);
      case 'payment.create':
        await _api.post('/orders/${payload['orderId']}/payments',
            body: payload['body'], idempotencyKey: key);
      case 'pickup.status':
        await _api.post('/pickups/${payload['pickupId']}/status',
            body: {
              'to_status': payload['to'],
              if (payload['remarks'] != null) 'notes': payload['remarks'],
            },
            idempotencyKey: key);
      default:
        throw ApiException('Op sync tidak dikenal: $op', 422);
    }
  }

  /// Ganti order temp (id negatif) dengan hasil server di cache.
  Future<void> _replaceTempOrder(Map<String, Object?> item, dynamic res) async {
    final db = await LocalDb.instance.db;
    final tempId = (item['entity_local_id'] as String?) ?? '';
    final data = res is Map && res['data'] is Map ? Map<String, dynamic>.from(res['data'] as Map) : <String, dynamic>{};
    if (tempId.isNotEmpty) {
      await db.delete('cache_orders', where: 'id = ?', whereArgs: [int.tryParse(tempId) ?? 0]);
    }
    if (data['id'] != null) {
      await db.insert(
        'cache_orders',
        {
          'id': (data['id'] as num).toInt(),
          'code': data['order_no']?.toString(),
          'status': data['status']?.toString(),
          'payload': jsonEncode(data),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }
}

/// Pemantau konektivitas → trigger sync otomatis saat kembali online.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService(this._sync);

  final SyncEngine _sync;
  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  bool get online => _online;

  Future<void> init() async {
    final c = await Connectivity().checkConnectivity();
    _online = !c.contains(ConnectivityResult.none);
    await _sub?.cancel();
    _sub = Connectivity().onConnectivityChanged.listen((results) async {
      final now = !results.contains(ConnectivityResult.none);
      if (now && !_online) {
        _online = true;
        notifyListeners();
        await _sync.sync();
      } else if (!now && _online) {
        _online = false;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
