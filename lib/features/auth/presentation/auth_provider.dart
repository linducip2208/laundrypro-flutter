import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/session_store.dart';

/// State auth global (PH17): restore + validasi token via /auth/me,
/// session expiry, dan logout paksa saat 401 dari ApiClient.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._api, this._session) {
    _api.onUnauthorized = handleUnauthorized;
  }

  final ApiClient _api;
  final SessionStore _session;

  bool _ready = false;
  String? _role;
  String? _name;
  bool _expired = false;

  bool get ready => _ready;
  bool get loggedIn => _role != null && !_expired;
  String? get role => _role;
  String? get name => _name;
  bool get sessionExpired => _expired;

  bool get isCourier => _normalizeRole(_role) == 'kurir';
  bool get canSeeMoney {
    final r = _normalizeRole(_role);
    return r == 'owner' || r == 'manager' || r == 'superadmin';
  }

  static String _normalizeRole(String? role) =>
      (role ?? '').toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');

  /// Restore sesi: ada token → validasi ke server. Token basi/invalid → logout.
  Future<void> restore() async {
    try {
      final token = await _session.token();
      if (token == null || token.isEmpty) {
        _ready = true;
        notifyListeners();
        return;
      }
      await refreshProfile();
    } catch (_) {
      // Offline / storage rusak: pakai role tersimpan (mode offline),
      // validasi ulang saat online berikutnya.
      _role ??= await _session.role();
      _name ??= await _session.name();
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    final me = await _api.get('/auth/me');
    final m = Map<String, dynamic>.from(me as Map);
    final user = m['user'] is Map ? Map<String, dynamic>.from(m['user'] as Map) : m;
    final rawRole = (m['role'] ?? user['role'] ?? await _session.role() ?? 'customer').toString();
    _role = _denormalizeRole(_normalizeRole(rawRole));
    _name = (user['name'] ?? await _session.name() ?? '').toString();
    _expired = false;
    notifyListeners();
  }

  static String _denormalizeRole(String normalized) {
    if (normalized == 'superadmin') return 'super-admin';
    return normalized;
  }

  Future<void> login(String email, String password) async {
    final res = await _api.post('/auth/login',
        body: {'email': email, 'password': password, 'device': 'flutter-app'}, auth: false);
    final m = Map<String, dynamic>.from(res as Map);
    final token = m['token']?.toString() ?? '';
    if (token.isEmpty) throw ApiException('Login gagal: token kosong.', 500);
    // Simpan sementara agar /auth/me terkirim, lalu validasi role dari server.
    await _session.save(token: token, role: 'customer', name: email);
    try {
      await refreshProfile();
      await _session.save(token: token, role: _role ?? 'customer', name: _name ?? email);
    } catch (_) {
      await _session.clear();
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } catch (_) {
      // Abaikan — sesi lokal tetap dibersihkan.
    } finally {
      await _session.clear();
      _role = null;
      _name = null;
      _expired = false;
      notifyListeners();
    }
  }

  /// Dipanggil ApiClient saat respons 401 (token dicabut/kedaluwarsa).
  Future<void> handleUnauthorized() async {
    if (_role == null) return;
    await _session.clear();
    _role = null;
    _name = null;
    _expired = true;
    notifyListeners();
  }

  void dismissExpired() {
    _expired = false;
    notifyListeners();
  }
}
