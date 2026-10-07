/// Lingkungan API: dev (default), staging, production.
/// Pilih via --dart-define=APP_ENV=staging|production
/// dan --dart-define=API_BASE_URL=https://... (wajib untuk production).
class AppEnv {
  static const name = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  static const _devUrl = 'http://127.0.0.1:8000/api/v1';
  static const _stagingUrl = String.fromEnvironment('API_STAGING_URL', defaultValue: 'http://127.0.0.1:8000/api/v1');

  static String get apiBaseUrl {
    final override = const String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) return override;
    return switch (name) {
      'production' => throw StateError('API_BASE_URL wajib di-set untuk production.'),
      'staging' => _stagingUrl,
      _ => _devUrl,
    };
  }

  static bool get isProduction => name == 'production';
}
