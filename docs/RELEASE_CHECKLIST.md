# Release Checklist — Tenant v3.0

## Pre-release (wajib)
- [ ] Backend: `composer install`, `php artisan migrate --force`, `php artisan test` FULL (semua Feature incl `TenantApiCompletenessV3Test`, `TenantIsolationTest`, `ApiContractTest`, `RbacMatrixTest`).
- [ ] Flutter: `flutter pub get`, `flutter analyze` 0 error, `flutter test` 18/18.
- [ ] Env prod: `APP_ENV=production`, `API_BASE_URL=https://laundrypro.whitelabel.co.id/api/v1` (jangan commit token).
- [ ] `flutter build apk --release` + `flutter build appbundle` ulang dari branch ini.
- [ ] Smoke prod: login 4 role, order→bayar→status→pickup→shift→laporan→notif→sync.

## Deploy
- [ ] Backend deploy tanpa `migrate:fresh` (hanya tambah endpoint, tidak ada migrasi skema di branch ini).
- [ ] Pastikan `tenant.subscription` aktif + cache reports 5 mnt per-tenant.
- [ ] Jangan merge/deploy tanpa approval (working rule). PR review terpisah backend/flutter.

## Post-release
- [ ] Monitor `outbox dead`, `429 throttle`, `409 idempotency`, `422 overpay/transition`.
- [ ] Backlog P2: `health/detailed` proteksi, `track` token-utama, `$fillable`, `inOutletScope`, proof display UI, envelope unify.

## Status
NOT PRODUCTION READY (honest) hingga FULL backend test + rebuild APK dari branch ini selesai. Tenant POS 97% coverage, 0 critical, 0 broken screens di Flutter.
