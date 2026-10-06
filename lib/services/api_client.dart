import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'session_store.dart';

/// HTTP client untuk LaundryPro API v1 (Laravel + Sanctum bearer token).
///
/// Endpoints (lihat routes/api.php di backend):
/// - POST /auth/login, GET /auth/me, POST /auth/logout
/// - GET/POST /orders, GET /orders/{id}, POST /orders/{id}/status
/// - GET /services, GET /customers, GET /pickups, POST /pickups/{id}/status
/// - POST /track (public, tanpa token)
class ApiClient {
  ApiClient(this._session);

  final SessionStore _session;

  Uri _u(String path, [Map<String, String>? query]) {
    final base = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({bool auth = true}) async {
    final h = {'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (auth) {
      final t = await _session.token();
      if (t != null && t.isNotEmpty) h['Authorization'] = 'Bearer $t';
    }
    return h;
  }

  dynamic _decode(http.Response r) {
    if (r.body.isEmpty) return null;
    return jsonDecode(r.body);
  }

  void _throwIfError(http.Response r, dynamic body) {
    if (r.statusCode >= 200 && r.statusCode < 300) return;
    final msg = body is Map
        ? (body['message'] ?? body['error'] ?? 'Request gagal (${r.statusCode})').toString()
        : 'Request gagal (${r.statusCode})';
    throw ApiException(msg, r.statusCode);
  }

  Future<Map<String, dynamic>> login({required String email, required String password}) async {
    final r = await http.post(
      _u('/auth/login'),
      headers: await _headers(auth: false),
      body: jsonEncode({'email': email, 'password': password, 'device': 'flutter-app'}),
    );
    final body = _decode(r);
    _throwIfError(r, body);
    return Map<String, dynamic>.from(body as Map);
  }

  Future<Map<String, dynamic>> me() async {
    final r = await http.get(_u('/auth/me'), headers: await _headers());
    final body = _decode(r);
    _throwIfError(r, body);
    return Map<String, dynamic>.from(body as Map);
  }

  Future<void> logout() async {
    try {
      await http.post(_u('/auth/logout'), headers: await _headers());
    } finally {
      await _session.clear();
    }
  }

  Future<List<dynamic>> orders({String? status}) async {
    final r = await http.get(
      _u('/orders', status == null ? null : {'status': status}),
      headers: await _headers(),
    );
    final body = _decode(r);
    _throwIfError(r, body);
    if (body is Map && body['data'] is List) return body['data'] as List;
    if (body is List) return body;
    return [];
  }

  Future<Map<String, dynamic>> orderDetail(int id) async {
    final r = await http.get(_u('/orders/$id'), headers: await _headers());
    final body = _decode(r);
    _throwIfError(r, body);
    if (body is Map && body['data'] is Map) return Map<String, dynamic>.from(body['data'] as Map);
    return Map<String, dynamic>.from(body as Map);
  }

  Future<void> updateOrderStatus(int id, String toStatus, {String? remarks}) async {
    final r = await http.post(
      _u('/orders/$id/status'),
      headers: await _headers(),
      // ignore: use_null_aware_elements — explicit null check lebih jelas untuk optional remarks.
      body: jsonEncode({'to_status': toStatus, if (remarks != null) 'remarks': remarks}),
    );
    _throwIfError(r, _decode(r));
  }

  Future<List<dynamic>> services() async {
    final r = await http.get(_u('/services'), headers: await _headers());
    final body = _decode(r);
    _throwIfError(r, body);
    if (body is Map && body['data'] is List) return body['data'] as List;
    if (body is List) return body;
    return [];
  }

  Future<List<dynamic>> pickups() async {
    final r = await http.get(_u('/pickups'), headers: await _headers());
    final body = _decode(r);
    _throwIfError(r, body);
    if (body is Map && body['data'] is List) return body['data'] as List;
    if (body is List) return body;
    return [];
  }

  Future<void> updatePickupStatus(int id, String toStatus) async {
    final r = await http.post(
      _u('/pickups/$id/status'),
      headers: await _headers(),
      body: jsonEncode({'to_status': toStatus}),
    );
    _throwIfError(r, _decode(r));
  }

  /// Public tracking tanpa login (no HP + nomor order).
  Future<Map<String, dynamic>> track({required String orderNo, required String phone}) async {
    final r = await http.post(
      _u('/track'),
      headers: await _headers(auth: false),
      body: jsonEncode({'order_no': orderNo, 'phone': phone}),
    );
    final body = _decode(r);
    _throwIfError(r, body);
    return Map<String, dynamic>.from(body as Map);
  }
}

class ApiException implements Exception {
  ApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
