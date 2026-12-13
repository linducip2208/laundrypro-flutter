# Flutter Implementation Status — v3.0
Branch `fix/tenant-api-completeness-v3`.

| Area | File | Status |
|---|---|---|
| Auth restore/login/logout/401 | `auth_provider.dart`, `login_screen.dart` | ✅ + Track publik tanpa login + env display |
| API client (GET/POST/PUT/PATCH/DELETE, timeout 15s, retry GET, Idempotency-Key, X-Request-ID) | `api_client.dart` | ✅ + test |
| Config prod default whitelabel | `app_config.dart` | ✅ `https://laundrypro.whitelabel.co.id/api/v1` |
| Orders list/search/filter/cache | `orders_screen.dart`, `orders_repository.dart` | ✅ temp OFFLINE preserved + test |
| Order detail (items/payments/history) | `order_detail_screen.dart` | ✅ flow `_flowMap` backend-aligned + receipt dialog + cancel via Wrap |
| POS create (outlet/customer/items/voucher) | `create_order_screen.dart` | ✅ qty int, all services + search, server final |
| Payments partial/full/outstanding | `order_detail_screen._payDialog` | ✅ method 6, reference `FL-<ms>`, overpay guard server |
| Pickups list/status | `pickups_screen.dart`, `pickups_repository.dart` | ✅ cache + outbox |
| Pickup detail/timeline/GPS/failed/cancel/proof | `PickupDetailScreen` **NEW** | ✅ |
| Track publik | `TrackScreen` | ✅ |
| Customers list/search/create | `customers_screen.dart`, `catalog_repository` | ✅ + idempotency key |
| Customer detail (orders/wallet/loyalty) + update | `CustomerDetailScreen` **UPGRADED** | ✅ detail/loyalty/wallet + edit dialog |
| Wallet/loyalty/voucher repo | `catalog_repository.dart` | ✅ `customerDetail/updateCustomer/loyalty/vouchers/inventoryDetail/activeShift/receipt` + test 6 |
| Dashboard + quick actions | `dashboard_screen.dart` | ✅ metrics + Order Baru/Sync |
| Outlets/Services/Inventory | `master_screens.dart` | ✅ Stateful future, low-stock filter |
| Shifts open/active/close | `ops_screens.dart` | ✅ cache outlets, 409/422 handled |
| Reports from/to | `ops_screens.dart` | ✅ date picker + reset |
| Notifications + detail | `ops_screens.dart` | ✅ bottom-sheet |
| Profile/help/about/logout | `ops_screens.dart` | ✅ dialogs |
| SyncCenter queue detail | `more_screen.dart` | ✅ pending list + delete per-item + clear dead |
| Offline SQLite + outbox + backoff + dead-letter | `local_db.dart`, `sync_engine.dart` | ✅ + test offline create/list |
| Tests | `test/api_client_test,offline_test,tenant_api_completeness_v3_test,widget_test` | ✅ 18/18 |
| Analyze | `flutter analyze` | ✅ 0 error (2 warnings fixed) |

Role gating UI: kurir `[Pickup,Lacak,Lainnya]`, staf `[Order,Pickup,Customer,Lainnya]`, `canSeeMoney` revenue. Enforcement final di Laravel.
