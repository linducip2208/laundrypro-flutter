# Offline Sync Report — v4.0 (aktual)

## Mekanisme

- SQLite `laundrypro.db`: cache_* + outbox (op, payload, idempotency_key UNIQUE, attempts, status).
- Outbox ops: `order.create`, `order.status`, `payment.create`, `pickup.status` (+remarks v4).
- Backoff 5s*2^n max 5m; 4xx (kecuali 429) → dead; 5xx/network → retry.
- Auto-sync saat connectivity kembali + app resume; SyncCenter: antrean, hapus item, hapus gagal, sync manual.

## Perbaikan v4

1. `LocalDb.reclaimSyncing()`: item `syncing` menggantung (crash) dikembalikan ke pending saat `sync()` mulai.
2. `pickup.status` membawa `notes`/`remarks` (alasan gagal tidak lagi hilang).
3. Upload bukti offline: tangkap `NetworkException` + pesan jelas (sebelumnya hanya ApiException).

## Verifikasi

- `flutter test`: 21/21 passed (api_client 5, offline 12, sync_engine 3, widget 1).
- `flutter analyze`: No issues found (0 error, 0 lint).
- Android debug APK: built OK (`app-debug.apk`, 151.5 MB, API prod whitelabel).
- Aturan konflik: server otoritatif untuk uang; retry aman via Idempotency-Key; pembayaran offline antre, tidak hilang diam-diam; tidak ada auto-retry duplikat pembayaran (satu key per enqueue).

## Batasan (jujur)

- `customer.create / shifts / proof / voucher.check` online-only (pesan offline eksplisit).
- SyncEngine unit test (backoff/markDead) belum ada — NOT TESTED.
- Recovery restart-app untuk outbox belum diuji E2E — NOT TESTED.
