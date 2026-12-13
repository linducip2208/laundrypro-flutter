import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

/// HTTP client LaundryPro API v1 (PH18).
/// - base URL per environment, tanpa hardcode di screen
/// - timeout 15s, retry GET idempoten dengan backoff
/// - X-Request-ID per request, Idempotency-Key untuk POST mutasi
/// - error mapping 401/403/404/409/422/429/5xx dari kontrak backend
/// - callback onUnauthorized (dipakai AuthProvider untuk logout paksa)
/// - http.Client injectable untuk unit test
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    Future<String?> Function()? tokenProvider,
    this.onUnauthorized,
  })  : _http = httpClient ?? http.Client(),
        _tokenProvider = tokenProvider;

  final http.Client _http;
  final Future<String?> Function()? _tokenProvider;

  /// Dipasang setelah AuthProvider dibuat (hindari circular init).
  Future<void> Function()? onUnauthorized;

  static const _timeout = Duration(seconds: 15);
  static const _maxRetries = 2;
  final _uuid = const Uuid();
  final _random = Random();

  Uri _u(String path, [Map<String, String>? query]) {
    final base = AppEnv.apiBaseUrl.endsWith('/')
        ? AppEnv.apiBaseUrl.substring(0, AppEnv.apiBaseUrl.length - 1)
        : AppEnv.apiBaseUrl;
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({bool auth = true, String? idempotencyKey}) async {
    final h = {'Content-Type': 'application/json', 'Accept': 'application/json', 'X-Request-ID': _uuid.v4()};
    if (auth) {
      final t = await _tokenProvider?.call();
      if (t != null && t.isNotEmpty) h['Authorization'] = 'Bearer $t';
    }
    if (idempotencyKey != null) h['Idempotency-Key'] = idempotencyKey;
    return h;
  }

  String newIdempotencyKey() => _uuid.v4();

  Future<dynamic> get(String path, {Map<String, String>? query, bool auth = true}) async {
    return _send('GET', path, query: query, auth: auth);
  }

  Future<dynamic> post(String path,
      {Object? body, bool auth = true, String? idempotencyKey, Map<String, String>? query}) async {
    return _send('POST', path, body: body, query: query, auth: auth, idempotencyKey: idempotencyKey);
  }

  Future<dynamic> put(String path,
      {Object? body, bool auth = true, String? idempotencyKey, Map<String, String>? query}) async {
    return _send('PUT', path, body: body, query: query, auth: auth, idempotencyKey: idempotencyKey);
  }

  Future<dynamic> patch(String path,
      {Object? body, bool auth = true, String? idempotencyKey, Map<String, String>? query}) async {
    return _send('PATCH', path, body: body, query: query, auth: auth, idempotencyKey: idempotencyKey);
  }

  Future<dynamic> delete(String path, {bool auth = true, Map<String, String>? query}) async {
    return _send('DELETE', path, query: query, auth: auth);
  }

  /// Public tracking tanpa login (no HP + nomor order).
  Future<Map<String, dynamic>> track({required String orderNo, required String phone}) async {
    final res = await post('/track', body: {'order_no': orderNo, 'phone': phone}, auth: false);
    return Map<String, dynamic>.from(res as Map);
  }

  /// Download bytes terotentikasi (mis. bukti pickup) dengan timeout sama.
  Future<List<int>> getBytes(String path) async {
    final token = await _tokenProvider?.call();
    final uri = _u(path);
    final headers = <String, String>{'Accept': '*/*', 'X-Request-ID': _uuid.v4()};
    if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    try {
      final response = await _http.get(uri, headers: headers).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) return response.bodyBytes;
      return _handle(response) as List<int>;
    } on TimeoutException {
      throw NetworkException('Download timeout. Coba lagi saat sinyal bagus.');
    } on SocketException {
      throw NetworkException('Tidak ada koneksi ke server.');
    }
  }
  /// Upload foto bukti pickup (multipart, max 5MB di server).
  Future<dynamic> uploadProof(int pickupId, List<int> bytes, String filename) async {
    final token = await _tokenProvider?.call();
    final req = http.MultipartRequest('POST', _u('/pickups/$pickupId/proof'));
    req.headers['Accept'] = 'application/json';
    if (token != null && token.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(http.MultipartFile.fromBytes('photo', bytes, filename: filename));
    try {
      final streamed = await req.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      return _handle(response);
    } on TimeoutException {
      throw NetworkException('Upload timeout. Coba lagi saat sinyal bagus.');
    } on SocketException {
      throw NetworkException('Tidak ada koneksi ke server.');
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
    String? idempotencyKey,
  }) async {
    final uri = _u(path, query);
    final headers = await _headers(auth: auth, idempotencyKey: idempotencyKey);
    final payload = body == null ? null : jsonEncode(body);

    var attempt = 0;
    while (true) {
      attempt++;
      try {
        final response = await switch (method) {
          'GET' => _http.get(uri, headers: headers),
          'POST' => _http.post(uri, headers: headers, body: payload),
          'PUT' => _http.put(uri, headers: headers, body: payload),
          'PATCH' => _http.patch(uri, headers: headers, body: payload),
          'DELETE' => _http.delete(uri, headers: headers),
          _ => throw ArgumentError('Metode HTTP tidak didukung: $method'),
        }.timeout(_timeout);
        return _handle(response);
      } on TimeoutException {
        if (method == 'GET' && attempt <= _maxRetries) {
          await Future<void>.delayed(_backoff(attempt));
          continue;
        }
        throw NetworkException(method == 'GET'
            ? 'Server tidak merespons. Periksa koneksi lalu coba lagi.'
            : 'Request timeout. Cek status order sebelum mengulang (hindari duplikasi).');
      } on SocketException {
        throw NetworkException('Tidak ada koneksi ke server. Coba lagi saat online.');
      } on HttpException catch (e) {
        throw NetworkException('Jaringan bermasalah: ${e.message}');
      }
    }
  }

  Duration _backoff(int attempt) => Duration(milliseconds: 400 * (1 << (attempt - 1)) + _random.nextInt(200));

  dynamic _handle(http.Response r) {
    dynamic body;
    if (r.body.isNotEmpty) {
      try {
        body = jsonDecode(r.body);
      } catch (_) {
        body = null;
      }
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    if (r.statusCode == 401) {
      // Jangan await: logout jalan async, error tetap dilempar ke pemanggil.
      onUnauthorized?.call();
    }
    final requestId = r.headers['x-request-id'];
    if (body is Map) {
      final m = Map<String, dynamic>.from(body);
      throw ApiException(
        (m['message'] ?? m['error'] ?? 'Request gagal (${r.statusCode})').toString(),
        r.statusCode,
        code: m['code']?.toString(),
        errors: m['errors'] is Map ? Map<String, dynamic>.from(m['errors'] as Map) : null,
        requestId: requestId,
      );
    }
    throw ApiException('Request gagal (${r.statusCode}).', r.statusCode, requestId: requestId);
  }

  void close() => _http.close();
}
