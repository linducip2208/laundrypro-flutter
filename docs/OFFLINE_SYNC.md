# Offline Sync — v5.0 (mekanisme + bukti)

Arsitektur: SQLite `laundrypro.db` (cache_* + outbox), `SyncEngine`, backoff
5 dtk×2^n (maks 5 mnt), 4xx→dead kecuali 429, network→retry+stop batch.

Cakupan outbox: `order.create`, `order.status`, `payment.create`, `pickup.status`
(+`notes`/`remarks` sejak v4). Online-only eksplisit: customer.create, shifts,
proof upload, voucher.check (pesan offline di UI).

Pemulihan crash: `reclaimSyncing()` mengembalikan baris `syncing`→`pending`
saat `sync()` mulai (diuji: unit langsung + simulasi crash lewat status
`syncing` manual lalu `sync()`). Restart proses fisik: NOT TESTED.

Bukti: `test/sync_engine_test.dart` 4 test + `offline_test.dart` 12 —
`flutter test` 22/22. Aturan konflik: server otoritatif untuk uang; satu
Idempotency-Key per enqueue; pembayaran offline antre, tak hilang, tak ganda.
