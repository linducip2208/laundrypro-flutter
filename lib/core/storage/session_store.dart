import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Backend penyimpanan sesi — secure di device, in-memory untuk test/widget-test
/// (platform channel secure storage tidak tersedia di test env dan bisa hang).
abstract class SessionBackend {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}

class SecureSessionBackend implements SessionBackend {
  final _s = const FlutterSecureStorage();

  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);

  @override
  Future<String?> read(String key) => _s.read(key: key);

  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class MemorySessionBackend implements SessionBackend {
  final _m = <String, String>{};

  @override
  Future<void> write(String key, String value) async => _m[key] = value;

  @override
  Future<String?> read(String key) async => _m[key];

  @override
  Future<void> delete(String key) async => _m.remove(key);
}

/// Penyimpanan sesi (Sanctum bearer token + info user). Token TIDAK PERNAH
/// di SharedPreferences / log — hanya secure storage.
class SessionStore {
  SessionStore([SessionBackend? backend]) : _b = backend ?? SecureSessionBackend();

  /// Untuk widget test — tidak menyentuh platform channel.
  SessionStore.memory() : _b = MemorySessionBackend();

  static const _tokenKey = 'lp_token';
  static const _roleKey = 'lp_role';
  static const _nameKey = 'lp_name';

  final SessionBackend _b;

  Future<void> save({required String token, required String role, required String name}) async {
    await _b.write(_tokenKey, token);
    await _b.write(_roleKey, role);
    await _b.write(_nameKey, name);
  }

  Future<String?> token() => _b.read(_tokenKey);
  Future<String?> role() => _b.read(_roleKey);
  Future<String?> name() => _b.read(_nameKey);

  Future<void> clear() async {
    await _b.delete(_tokenKey);
    await _b.delete(_roleKey);
    await _b.delete(_nameKey);
  }
}
