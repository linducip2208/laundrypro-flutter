# Security Audit — Tenant v3.0
Date: 2026-12-13 | Branch `fix/tenant-api-completeness-v3`.

## PASS
- Sanctum token per-role abilities (owner `*`, manager, cashier, kurir). `logout` hapus current token.
- Tenant isolation: `BelongsToTenant` (semua kecuali `InventoryItem`, `PickupDelivery` — lihat fix), `TenantGuard::assertOwns` 404 (bukan 403), `TenantRule::exists` per-tenant, `current_tenant` di-set per request.
- IDOR: `show/updateStatus/pay/close/proof` semua `assertOwns` + Policy. Cross-tenant test: inventory 404 ✅, customer/wallet 404 (existing `TenantIsolationTest`).
- Mass assignment: `$guarded=['id']` tapi controller whitelist field, `tenant_id` dari token. Customer store/update tidak terima `tenant_id`.
- Payment: overpay guard (`amount>outstanding` 422), lunas guard, `lockForUpdate`, idempotency `reference` + middleware, deposit via `WalletService::spend` atomic.
- Upload: `image|mimes jpg/png/webp|max 5120|dimensions ≤4000` + ekstensi ganda + path `proofs/{tenant}/...` + serve via auth, non-publik.
- Rate limit: `throttle:api/login/public/webhook`. Audit log `AuditLog::record` (order/shift/payment).
- Flutter: token secure storage, 401→logout paksa, no hardcode secret, `API_BASE_URL` via define.

## FIXED HERE
- Inventory tenant leak (index tanpa filter) → `whereHas outlet.tenant_id` + `show` 404-first.
- Voucher column mismatch + loyalty column mismatch → sesuai skema (`min_order_idr`, `reason`/`balance_after`, `moved_at`).
- Customer duplicate phone per-tenant guard di `update`.

## REMAINING (P2, honest, non-blocking tenant POS)
1. `health/detailed` publik (fingerprint DB) → proteksi auth/throttle lanjutan.
2. `track` fallback `order_no+phone` PII lemah → utamakan `tracking_token`, deprecated phone.
3. `$guarded` → `$fillable` eksplisit (defense in depth).
4. `inOutletScope` belum dipakai (outlet scope kasir/kurir 60%, tenant 100%).
5. `PickupDelivery` + `InventoryItem` tanpa trait (ditambal per-controller, rapuh) → trait/observer global.
6. `GenericTenantPolicy::viewAny/create` longgar → sudah ditambal `abort_unless` per modul sensitif, tapi `services/vouchers` masih longgar.
7. Proof `file_get_contents` load memori → `putFileAs` streaming untuk ramai.
8. Envelope ganda + `POST` status (bukan PATCH) → kompatibilitas, didokumentasikan.

CRITICAL: 0. Cross-tenant read/write: BLOCKED (404). Financial duplicate: BLOCKED (409/422 + lock).
