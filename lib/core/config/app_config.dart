/// Lingkungan API: dev (default), staging, production.
/// Pilih via --dart-define=APP_ENV=staging|production
/// dan --dart-define=API_BASE_URL=https://... (opsional untuk production).
/// Production default → https://laundrypro.whitelabel.co.id/api/v1
class AppEnv {
  static const name = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  static const _devUrl = 'http://127.0.0.1:8000/api/v1';
  static const _stagingUrl = String.fromEnvironment('API_STAGING_URL', defaultValue: 'http://127.0.0.1:8000/api/v1');
  static const _prodDefaultUrl = 'https://laundrypro.whitelabel.co.id/api/v1';

  static String get apiBaseUrl {
    final override = const String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) return override;
    return switch (name) {
      'production' => _prodDefaultUrl,
      'staging' => _stagingUrl,
      _ => _devUrl,
    };
  }

  static bool get isProduction => name == 'production';
}
