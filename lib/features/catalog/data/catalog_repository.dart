import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/local_db.dart';

/// Cache baca untuk katalog (services/outlets/customers) — PH19/PH21.
class CatalogRepository {
  CatalogRepository(this._api);

  final ApiClient _api;

  List<Map<String, dynamic>> _asList(dynamic res) {
    if (res is Map && res['data'] is List) {
      return (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (res is List) return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<List<Map<String, dynamic>>> _cachedOrRefresh(
    String table,
    String path, {
    Map<String, String>? query,
  }) async {
    final cachedRows = await LocalDb.instance.all(table);
    final cached = cachedRows
        .map((r) => Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map))
        .toList();
    try {
      final fresh = _asList(await _api.get(path, query: query));
      final db = await LocalDb.instance.db;
      await db.delete('cache_$table');
      await LocalDb.instance.putAll(
          table,
          fresh
              .map((o) => {
                    'id': (o['id'] as num?)?.toInt() ?? 0,
                    'code': (o['code'] ?? o['order_no'] ?? o['slug'] ?? o['phone'] ?? o['name'])?.toString(),
                    'status': o['status']?.toString(),
                    'payload': jsonEncode(o),
                  })
              .toList());
      return fresh;
    } on NetworkException {
      return cached;
    }
  }

  Future<List<Map<String, dynamic>>> services() =>
      _cachedOrRefresh('services', '/services', query: {'per_page': '100'});

  Future<List<Map<String, dynamic>>> outlets() => _cachedOrRefresh('outlets', '/outlets');

  Future<List<Map<String, dynamic>>> customers({String? search}) async {
    final cached = await LocalDb.instance.all('customers', search: search);
    final fromCache = cached
        .map((r) => Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map))
        .toList();
    try {
      final fresh = _asList(await _api.get('/customers', query: {
        if (search != null && search.isNotEmpty) 'search': search,
        'per_page': '50',
      }));
      if (search == null || search.isEmpty) {
        final db = await LocalDb.instance.db;
        await db.delete('cache_customers');
        await LocalDb.instance.putAll(
            'customers',
            fresh
                .map((o) => {
                      'id': (o['id'] as num?)?.toInt() ?? 0,
                      'code': o['phone']?.toString(),
                      'payload': jsonEncode(o),
                    })
                .toList());
      }
      return fresh;
    } on NetworkException {
      return fromCache;
    }
  }

  Future<Map<String, dynamic>> wallet(int customerId) async {
    final res = await _api.get('/customers/$customerId/wallet');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  Future<Map<String, dynamic>> customerDetail(int customerId) async {
    final res = await _api.get('/customers/$customerId');
    final data = res is Map && res['data'] is Map
        ? Map<String, dynamic>.from(res['data'] as Map)
        : Map<String, dynamic>.from(res as Map);
    return data;
  }

  Future<Map<String, dynamic>> updateCustomer(int customerId, Map<String, dynamic> body) async {
    final res = await _api.patch('/customers/$customerId', body: body);
    final data = res is Map && res['data'] is Map
        ? Map<String, dynamic>.from(res['data'] as Map)
        : Map<String, dynamic>.from(res as Map);
    return data;
  }

  Future<Map<String, dynamic>> loyalty(int customerId) async {
    final res = await _api.get('/customers/$customerId/loyalty');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> vouchers() async {
    final res = await _api.get('/vouchers');
    if (res is Map && res['data'] is List) {
      return (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return _asList(res);
  }

  Future<Map<String, dynamic>> checkVoucher(String code, int subtotalIdr) async {
    final res = await _api.post('/vouchers/check', body: {'code': code, 'subtotal_idr': subtotalIdr});
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  Future<Map<String, dynamic>> createCustomer(Map<String, dynamic> body) async {
    final res = await _api.post('/customers', body: body, idempotencyKey: _api.newIdempotencyKey());
    final data = res is Map && res['data'] is Map
        ? Map<String, dynamic>.from(res['data'] as Map)
        : Map<String, dynamic>.from(res as Map);
    return data;
  }

  Future<Map<String, dynamic>> inventoryDetail(int id) async {
    final res = await _api.get('/inventory/$id');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  Future<Map<String, dynamic>?> activeShift({int? outletId}) async {
    try {
      final res = await _api.get('/shifts/active', query: {
        if (outletId != null) 'outlet_id': '$outletId',
      });
      return Map<String, dynamic>.from((res as Map)['data'] as Map);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> receipt(int orderId) async {
    final res = await _api.get('/orders/$orderId/receipt');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }
}
