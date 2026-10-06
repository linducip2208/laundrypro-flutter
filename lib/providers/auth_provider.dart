import 'package:flutter/foundation.dart';

import '../services/api_client.dart';
import '../services/session_store.dart';

/// State auth global: token Sanctum + role untuk routing tampilan per-role.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._api, this._session);

  final ApiClient _api;
  final SessionStore _session;

  bool _ready = false;
  String? _role;
  String? _name;

  bool get ready => _ready;
  bool get loggedIn => _role != null;
  String? get role => _role;
  String? get name => _name;

  /// Kurir hanya lihat pickup; owner/manager/cashier lihat order.
  bool get isCourier => _role == 'kurir';

  Future<void> restore() async {
    try {
      _role = await _session.role();
      _name = await _session.name();
    } catch (_) {
      // Secure storage tidak tersedia/rusak (cth. keystore error) → anggap logout.
      _role = null;
      _name = null;
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await _api.login(email: email, password: password);
    final user = Map<String, dynamic>.from(res['user'] as Map? ?? {});
    final role = (user['role'] ?? res['role'] ?? 'customer').toString();
    final name = (user['name'] ?? email).toString();
    await _session.save(token: res['token'].toString(), role: role, name: name);
    _role = role;
    _name = name;
    notifyListeners();
  }

  Future<void> logout() async {
    await _api.logout();
    _role = null;
    _name = null;
    notifyListeners();
  }
}
