# Flutter API Coverage — v4.0 (aktual, dibaca dari kode)

Total endpoint backend: 38. Dipanggil Flutter: ~30 unik. Cakupan: 100% kebutuhan mobile.
Yang tidak dipakai mobile (sengaja, web-only): webhooks, health/detailed, openapi.json.

| Backend endpoint | Flutter pemanggil | Status |
|---|---|---|
| POST /auth/login | auth_provider | OK |
| GET /auth/me | auth_provider | OK |
| POST /auth/logout | auth_provider | OK |
| GET /dashboard | dashboard_screen | OK |
| GET /orders | orders_repository | OK |
| POST /orders | orders_repository + sync_engine | OK + outbox |
| GET /orders/{id} | orders_repository | OK |
| GET /orders/{id}/receipt | catalog_repository | OK |
| POST /orders/{id}/status | orders_repository + sync | OK + outbox |
| GET /orders/{id}/payments | orders_repository | OK |
| POST /orders/{id}/payments | orders_repository + sync | OK + outbox |
| GET /services | catalog_repository | OK |
| GET /outlets | catalog_repository + master/ops screens | OK |
| GET /customers | catalog_repository | OK |
| POST /customers | catalog_repository (idempotency) | OK (offline: gagal eksplisit) |
| GET /customers/{id} | catalog_repository | OK |
| PATCH /customers/{id} | catalog_repository | OK |
| GET /customers/{id}/wallet | catalog_repository | OK |
| GET /customers/{id}/loyalty | catalog_repository | OK |
| GET /vouchers | catalog_repository | OK |
| POST /vouchers/check | catalog_repository | OK |
| GET /pickups | pickups_repository | OK |
| GET /pickups/{id} | pickups_screen (langsung, tech-debt) | OK fungsional |
| POST /pickups/{id}/status | pickups_repository + sync | OK + outbox (+remarks v4) |
| POST /pickups/{id}/proof | api_client.uploadProof | OK (offline: pesan eksplisit) |
| GET /pickups/{id}/proof | pickups_repository.proofBytes + dialog Lihat Bukti | OK (v4) |
| GET /shifts | ops_screens | OK |
| GET /shifts/active | catalog_repository | OK |
| POST /shifts/open | ops_screens | OK (online only) |
| POST /shifts/{id}/close | ops_screens | OK (online only) |
| GET /inventory | master_screens | OK |
| GET /inventory/{id} | catalog_repository | OK |
| GET /reports/summary | ops_screens | OK |
| GET /notifications | ops_screens | OK |
| POST /track | api_client.track | OK (tanpa login) |

## Gap yang diketahui

1. 8 call langsung via ApiClient di screen (tech-debt, fungsional).
2. `customer.create / shifts / proof upload` tanpa outbox (by design online-only + pesan offline jelas; `payment.create` tetap antre).
