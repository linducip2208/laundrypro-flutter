# API Gap Analysis — v3.0
Date: 2026-12-13

## FIXED in this branch
1. `InventoryItem` tanpa `BelongsToTenant` + index tanpa filter tenant wajib → **FIXED**: `whereHas outlet.tenant_id` wajib di `index`, `show` 404-first sebelum `authorize` (403→404, anti leak).
2. `PUT/PATCH /customers/{id}` missing → **ADDED** + duplicate phone guard per-tenant + test.
3. `GET /customers/{id}` tidak dipakai Flutter → **INTEGRATED** ke detail (orders 10 + tier + wallet).
4. `GET /customers/{id}/loyalty` missing → **ADDED** (tier + points + history 20, kolom `reason`/`balance_after` sesuai skema).
5. `GET /vouchers` missing → **ADDED** (aktif + valid, 100 limit). Kolom fix: `min_order_idr`/`max_discount_idr` (bukan `min_spend_idr`).
6. `GET /shifts/active` missing → **ADDED** (kasir buka aplikasi langsung tahu shift terbuka).
7. `GET /inventory/{id}` missing → **ADDED** (`moved_at` untuk movements, bukan `created_at`).
8. `GET /orders/{id}/receipt` missing → **ADDED** (struk: outlet/customer/items/subtotal/diskon/pajak/antar/total/bayar/sisa/payments/voucher).
9. Order status flow Flutter divergen (tanpa `quality_control`) → **ALIGNED** ke `UpdateOrderStatusAction::FLOW`.
10. Pickup detail/timeline/GPS/failed/cancelled → **ADDED** `PickupDetailScreen`.

## INTENTIONALLY OUT OF SCOPE (documented, not fabricated)
- Expenses / gross-net profit / COGS: backend tidak punya ledger expenses → `reports/summary` tetap revenue=paid, outstanding, by_status, by_method, top_services. Tidak ada profit palsu.
- Wallet topup/adjust/redeem via API: mutasi via web + `deposit` payment method yang sudah atomic. Tidak ada endpoint topup langsung agar tidak bypass audit.
- Loyalty earn/redeem tiers CRUD: hanya read (tier + history). Earn otomatis via `AwardPointsAction` server.
- Inventory mutasi (in/out/adjust/opname/transfer): by design read-only di API, mutasi via web. `show` + `movements` read sudah cukup untuk monitoring.
- Notifications read/unread: model adalah outbound log (`queued/sent/delivered/failed`), bukan inbox. Tidak ada konsep read. Index + filter + detail sudah benar.
- Services/outlets CRUD: read-only untuk kasir. Master via web.
- Order photos: model `OrderPhoto` ada tapi tidak ada endpoint API — tidak dipakai tenant POS, backlog web.
- Staff/roles/providers CRUD, audit-log, search global: web-only, bukan blokir POS.
- Proof display (GET binary): API ada, UI belum — backlog minor, upload sudah jalan + validasi 5MB/dimensi.

## REMAINING HARDENING BACKLOG (P2, non-blocking)
- `health/detailed` publik + `track` fallback phone PII → proteksi/throttle lanjutan di backend.
- `$guarded=['id']` → `$fillable` eksplisit (saat ini aman karena whitelist, tapi rapuh).
- `inOutletScope` belum dipakai di controller (outlet scope kasir/kurir) — tenant scope sudah 100%, outlet scope 60%.
- Envelope ganda (Resource vs ApiResponse) + `updateStatus` return `{order}` mentah — didokumentasikan di CONTRACT, tidak diubah agar tidak breaking.
- `POST` untuk status (bukan PATCH) — dipertahankan demi kompatibilitas Flutter + idempotency middleware.
