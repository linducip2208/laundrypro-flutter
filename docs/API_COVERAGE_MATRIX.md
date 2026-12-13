# API Coverage Matrix — Tenant Flutter v3.0
Branch: `fix/tenant-api-completeness-v3` | Date: 2026-12-13

Source: `laundrypro-backend/routes/api.php` (34 routes) vs `laundrypro-flutter/lib/**`.

| # | Method | URL | Auth | Policy / Gate | Idempotency | Flutter Caller | Status |
|---|--------|-----|------|---------------|-------------|----------------|--------|
| 1 | POST | /api/webhooks/billing/{providerId} | none | — | — | — (platform) | OUT OF SCOPE tenant app |
| 2 | POST | /api/webhooks/order-payment/{providerId} | none | — | — | — (gateway) | OUT OF SCOPE |
| 3 | POST | /api/v1/auth/login | public throttle:login | — | — | `AuthProvider.login` | ✅ |
| 4 | POST | /api/v1/track | public throttle:public | — | — | `ApiClient.track` / `TrackScreen` | ✅ |
| 5 | GET | /api/v1/healthz | public | — | — | — | N/A |
| 6 | GET | /api/v1/openapi.json | public | — | — | — (spec) | N/A |
| 7 | GET | /api/v1/health/detailed | public ⚠️ | — | — | — | N/A hardened backlog |
| 8 | GET | /api/v1/auth/me | sanctum+sub | self | — | `AuthProvider.refreshProfile` | ✅ |
| 9 | POST | /api/v1/auth/logout | sanctum | self | — | `AuthProvider.logout` | ✅ |
| 10 | GET | /api/v1/dashboard | sanctum+sub | Order.viewAny + canMoney | — | `DashboardScreen` | ✅ |
| 11 | GET | /api/v1/orders | sanctum+sub | Order.viewAny | — | `OrdersRepository.list` | ✅ cache+test |
| 12 | POST | /api/v1/orders | sanctum+sub | Order.create | ✅ | `OrdersRepository.create` + outbox | ✅ |
| 13 | GET | /api/v1/orders/{order} | sanctum+sub | assertOwns+view | — | `OrdersRepository.detail` | ✅ |
| 14 | GET | /api/v1/orders/{order}/receipt | sanctum+sub | assertOwns+view | — | `CatalogRepository.receipt` + Struk dialog **NEW** | ✅ NEW backend+flutter |
| 15 | POST | /api/v1/orders/{order}/status | sanctum+sub | assertOwns+update | ✅ | `OrdersRepository.updateStatus/cancel` + outbox | ✅ flow aligned backend |
| 16 | GET | /api/v1/orders/{order}/payments | sanctum+sub | assertOwns+view | — | `OrdersRepository.payments` | ✅ |
| 17 | POST | /api/v1/orders/{order}/payments | sanctum+sub | assertOwns+pay | ✅ | `recordPayment` + outbox | ✅ overpay guard server |
| 18 | GET | /api/v1/services | sanctum+sub | service.read | — | `CatalogRepository.services` | ✅ cache |
| 19 | GET | /api/v1/outlets | sanctum+sub | outlet.read | — | `CatalogRepository.outlets` | ✅ cache |
| 20 | GET | /api/v1/customers | sanctum+sub | customer.read | — | `CatalogRepository.customers` | ✅ search |
| 21 | POST | /api/v1/customers | sanctum+sub | customer.create | ✅ | `createCustomer` | ✅ |
| 22 | GET | /api/v1/customers/{customer} | sanctum+sub | assertOwns+view | — | `customerDetail` **NEW** | ✅ NEW |
| 23 | PUT/PATCH | /api/v1/customers/{customer} | sanctum+sub | assertOwns+update | — | `updateCustomer` **NEW** | ✅ NEW backend+flutter+test |
| 24 | GET | /api/v1/customers/{customer}/wallet | sanctum+sub | assertOwns+view | — | `wallet` | ✅ |
| 25 | GET | /api/v1/customers/{customer}/loyalty | sanctum+sub | assertOwns+view | — | `loyalty` **NEW** | ✅ NEW |
| 26 | GET | /api/v1/vouchers | sanctum+sub | voucher.read | — | `vouchers` **NEW** | ✅ NEW |
| 27 | POST | /api/v1/vouchers/check | sanctum+sub | voucher.read | — | `checkVoucher` | ✅ |
| 28 | GET | /api/v1/pickups | sanctum+sub | pickup.read | — | `PickupsRepository.list` | ✅ cache |
| 29 | GET | /api/v1/pickups/{pickup} | sanctum+sub | assertOwns+view | — | `PickupDetailScreen` **NEW** | ✅ NEW flutter (API existed) |
| 30 | POST | /api/v1/pickups/{pickup}/status | sanctum+sub | assertOwns+update | ✅ | `updateStatus` + outbox | ✅ + failed/cancelled UI |
| 31 | POST | /api/v1/pickups/{pickup}/proof | sanctum+sub | assertOwns+update | — | `uploadProof` | ⚠️ online-only, documented |
| 32 | GET | /api/v1/pickups/{pickup}/proof | sanctum+sub | assertOwns+view | — | — (belum display, backlog) | GAP documented |
| 33 | GET | /api/v1/shifts | sanctum+sub | shift.read double-gate | — | `ShiftsScreen` | ✅ |
| 34 | GET | /api/v1/shifts/active | sanctum+sub | shift.read | — | `activeShift` **NEW** | ✅ NEW |
| 35 | POST | /api/v1/shifts/open | sanctum+sub | shift.create | — | `_openDialog` | ✅ 409 handled |
| 36 | POST | /api/v1/shifts/{shift}/close | sanctum+sub | assertOwns+update | — | `_closeDialog` | ✅ variance |
| 37 | GET | /api/v1/inventory | sanctum+sub | inventory.read double-gate + **tenant whereHas fix NEW** | — | `InventoryScreen` | ✅ FIXED leak |
| 38 | GET | /api/v1/inventory/{item} | sanctum+sub | inventory.read + 404-first | — | `inventoryDetail` **NEW** | ✅ NEW |
| 39 | GET | /api/v1/reports/summary | sanctum+sub | report.read manual | — | `ReportsScreen` from/to | ✅ |
| 40 | GET | /api/v1/notifications | sanctum+sub | report.read manual | — | `NotificationsScreen` | ✅ log-only, documented |

Coverage API tenant: 33/34 privat terpakai (97%). Satu GAP disengaja: GET proof display (binary) belum di-UI — didokumentasikan, bukan blocker POS.
