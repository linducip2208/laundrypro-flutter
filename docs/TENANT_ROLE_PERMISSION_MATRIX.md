# Tenant Role Permission Matrix — v3.0
Source: `AuthController@login` abilities + Policies + `DashboardController::canMoney`.

| Capability | Owner | Manager | Cashier | Kurir |
|---|---|---|---|---|
| auth login/me/logout | ✅ | ✅ | ✅ | ✅ |
| dashboard ops | ✅ | ✅ | ✅ (tanpa money) | ✅ (tanpa money) |
| dashboard money (revenue/outstanding) | ✅ `report.read` | ✅ | ❌ | ❌ |
| orders read/list/detail | ✅ | ✅ | ✅ | ✅ (via pickup order) |
| orders create (POS) | ✅ | ✅ | ✅ `order.create` | ❌ |
| orders update_status | ✅ | ✅ | ✅ `order.update_status` | ❌ |
| orders cancel (via status cancelled) | ✅ | ✅ | ✅ | ❌ |
| orders void (Policy `void`, web-only) | ✅ | ✅ | ❌ | ❌ |
| orders receipt | ✅ | ✅ | ✅ | ❌ |
| payments read/record (incl. deposit) | ✅ | ✅ | ✅ `payment.create` + overpay guard | ❌ |
| customers read/search/detail | ✅ | ✅ | ✅ | ❌ |
| customers create/update | ✅ | ✅ | ✅ | ❌ |
| wallet/loyalty read | ✅ | ✅ | ✅ | ❌ |
| vouchers list/check | ✅ | ✅ | ✅ | ❌ |
| pickups read/detail | ✅ | ✅ | ✅ | ✅ `pickup.read` |
| pickups status (assigned/enroute/arrived/completed/failed/cancelled) | ✅ | ✅ | ✅ | ✅ `pickup.update` + courier-assignment check |
| pickups proof upload/view | ✅ | ✅ | ✅ | ✅ |
| shifts read/active/open/close | ✅ | ✅ `shift.*` | ✅ `shift.create` / close own | ❌ |
| inventory read/detail/low-stock | ✅ | ✅ | ✅ `inventory.read` | ❌ |
| reports summary | ✅ | ✅ `report.read` | ❌ | ❌ |
| notifications log | ✅ | ✅ `report.read` | ❌ | ❌ |
| services/outlets read | ✅ | ✅ | ✅ | ✅ (pickup outlet) |

STRICT EXCLUSION (tidak ada di tenant app):
- No platform Super Admin dashboard, no cross-tenant admin, no subscription admin UI.
- Backend `isSuperAdmin` bypass tetap ada tapi tidak ada layar Flutter yang memakainya.

Flutter gating: `isCourier` (tabs Pickup/Lacak/Lainnya), `canSeeMoney` (owner/manager/super-admin), staff vs kurir di `MoreScreen`. Enforcement final tetap Laravel Policy + `TenantGuard::assertOwns` (404, bukan 403).
