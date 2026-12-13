# API Request/Response Contract — Tenant v3.0
Base: `https://laundrypro.whitelabel.co.id/api/v1` | Auth: `Bearer Sanctum` | Envelope: Resource `{data,links,meta}` ATAU `ApiResponse {success,data,request_id}` (didokumentasikan per endpoint, tidak diubah agar tidak breaking).

## Auth
- POST /auth/login `{email,password,device?}` → 200 `{token,user}` / 402 subscription / 403 inactive / 422 validation. Throttle login.
- GET /auth/me → `{user,role,tenant}`.
- POST /auth/logout → `{ok:true}`.

## Orders
- GET /orders `?status?&per_page=50` → Resource paginate `OrderResource`.
- POST /orders (idempotency) `{outlet_id,customer_phone,customer_name?,items[{service_id,qty,unit:kg|pcs|set|meter,unit_price_idr}],notes?,discount_idr?,discount_percent?,garment_count?,stain_notes?,delivery_fee_idr?,duration_hours?,type?,voucher_code?,loyalty_redeem_points?}` → 201 `OrderResource`. Server hitung final, Flutter estimasi saja. Integer Rupiah, qty boleh desimal (validasi `min:0.1`).
- GET /orders/{id} → `OrderResource` + `customer,outlet,items.service,statusHistory,payments,voucher`.
- GET /orders/{id}/receipt **NEW** → `{order_no,status,payment_status,outlet,customer,items,subtotal_idr,discount_idr,tax_idr,delivery_fee_idr,total_idr,paid_idr,outstanding_idr,payments,voucher,created_at}`.
- POST /orders/{id}/status (idempotency) `{to_status,remarks?}` → FLOW backend: received→washing/cancelled, washing→drying/cancelled, drying→ironing/cancelled, ironing→quality_control/packing/cancelled, QC→packing/cancelled, packing→ready/cancelled, ready→delivered/completed/cancelled, delivered→completed. Error 422 jika transisi ilegal.
- GET /orders/{id}/payments → paginate 20 `PaymentResource`.
- POST /orders/{id}/payments (idempotency) `{method:cash|transfer|qris|ewallet|card|deposit,amount_idr≥1,reference?,provider_id?,notes?}` → 201. Guard: overpay 422, lunas 422, reference sama nominal beda 409. Deposit → `WalletService::spend` atomic.

## Customers/Wallet/Loyalty/Voucher
- GET /customers `?search?&per_page=50` → Resource + `wallet`.
- POST /customers (idempotency) `{name,phone,email?}` → 201. `tenant_id` dari token, duplicate phone per-tenant 422 (update) / DB unique (store).
- GET /customers/{id} → + `wallet,loyaltyTier,orders(10)`.
- PUT/PATCH /customers/{id} **NEW** `{name?,phone?,email?}` → 200. 404 cross-tenant.
- GET /customers/{id}/wallet → `{balance_idr,total_topup_idr,total_spent_idr,transactions[20]}`.
- GET /customers/{id}/loyalty **NEW** → `{customer_id,loyalty_points,tier,history[20:{id,points,type,order_id,reason,balance_after,occurred_at}]}`.
- GET /vouchers **NEW** → list aktif valid `[{id,code,type,value,min_order_idr,max_discount_idr,valid_until,usage_limit,used_count}]` max 100.
- POST /vouchers/check `{code,subtotal_idr}` → `{code,type,discount_idr}` / 404 / 422.

## Pickup/Proof
- GET /pickups `?status?&per_page?` → `PickupResource` + `order`.
- GET /pickups/{id} → + `order,events`.
- POST /pickups/{id}/status (idempotency) `{to_status:assigned|enroute|arrived|completed|failed|cancelled,notes?,lat?,lng?}`.
- POST /pickups/{id}/proof multipart `photo(image/jpg/png/webp ≤5MB ≤4000px)+note?` → 201 `{path}`. Path `proofs/{tenant}/{pickup}_{time}.ext`, non-publik.
- GET /pickups/{id}/proof → binary file / 404.

## Shifts/Inventory/Reports/Notifications/Dashboard/Track
- GET /shifts `?outlet_id?&status=open|closed&per_page?` → paginated. POST /shifts/open `{outlet_id,opening_balance_idr 0-1M,opening_notes?}` → 201 / 409 duplicate. GET /shifts/active **NEW** `?outlet_id?` → open shift / 404. POST /shifts/{id}/close `{closing_balance_idr,closing_notes?}` → `{shift,expected,variance}` + `cash_sales` (cash success dalam rentang shift).
- GET /inventory `?outlet_id?&low_stock?&search?&per_page?` → **tenant wajib** `whereHas outlet.tenant_id` (FIX). GET /inventory/{id} **NEW** → + `outlet,movements[20 by moved_at]` / 404 cross-tenant.
- GET /reports/summary `?from?&to?&outlet_id?` → `{period,orders,revenue_idr=Σpaid, outstanding,by_status,by_payment_method,top_services[5]}` cache 5 mnt per-tenant.
- GET /notifications `?status?&channel?&per_page?` → outbound log paginate (bukan inbox, tidak ada read flag).
- GET /dashboard → ops + `revenue_today/revenue_month/outstanding` hanya jika `canMoney`, + `recent_orders[5]`.
- POST /track (public) `{order_no+phone} OR {tracking_token}` → order + customer(name,phone) + items + history + total/paid. PII note: fallback phone mudah ditebak, backlog hardening.

Error: ApiResponse `{success:false,message,errors?,code?,request_id}` + `X-Request-ID`. 401→logout paksa Flutter, 409 idempotency conflict, 422 validation, 429 throttle, 404 TenantGuard (anti leak).
