# Offline Sync Architecture — v3.0

Tables: `cache_orders/customers/services/outlets/pickups` + `cache_meta` + `outbox(id,op,entity,entity_local_id,payload,idempotency_key,status:pending|syncing|failed|dead,attempts,last_error,created_at,updated_at)`.

Flow:
1. Read: cache-first (`OrdersRepository.list`, `CatalogRepository._cachedOrRefresh`, `PickupsRepository.list`). `putAll` replace + `setMeta`. Orders: `delete id>0` saja agar temp `OFFLINE-<neg>` tidak hilang, lalu gabung temp.
2. Write online: POST langsung dengan `Idempotency-Key: uuid v4`. Server dedup via `reference` (payments) + idempotency middleware.
3. Write offline (`NetworkException`): tulis cache temp + `enqueue(op,payload,key)`. Ops: `order.create`, `order.status`, `payment.create`, `pickup.status`. Proof TIDAK di-queue (butuh file, online-only, UI jelas).
4. Sync: `SyncEngine.sync()` batch 20, `pending` = `pending|failed`, backoff `5s*2^n max 5min` via `updated_at` vs `attempts`. `markSyncing` TIDAK reset attempts (fix). `markSynced` delete. `markFailed` attempts+1. 4xx (kecuali 429) → `markDead` status `dead` (tidak dihitung pending, tidak retry selamanya). `pendingCount` hanya pending/failed/syncing.
5. Trigger: manual SyncCenter, `ConnectivityService` onConnectivityChanged, `app resume` via `_Gate.didChangeAppLifecycleState`.
6. UI: `OfflineBanner`, `pendingSync` badge `cloud_upload`, `SyncCenterScreen` list op/entity/attempts/error/key + hapus per-item + `clearDead`, `lastError`, `syncing` spinner.

Rules dipatuhi:
- Tidak pernah mark synced sebelum server 2xx (`markSynced` hanya setelah `_push` sukses).
- Tidak silently discard: `failed`/`dead` tetap di DB + tampil di UI + bisa retry/hapus manual.
- Tidak retry validasi permanen selamanya: 4xx→dead.
- Tidak duplikat payment/order: `Idempotency-Key` + `reference` + lock `RecordPaymentAction` + `CreateOrderAction` idempotency.
- Optimistic UI diberi label pending, bukan confirmed (badge + `OFFLINE-`).
- Secure storage: token hanya `flutter_secure_storage`, tidak di log/prefs. Cache SQLite tidak menyimpan token.

Backoff bug fixed, temp-delete bug fixed, dead-letter added. Tests: `offline_test` create-temp+outbox + list-cache.
