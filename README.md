# LaundryPro Mobile

Flutter all-in-one role-based untuk LaundryPro SaaS (backend: `linducip2208/laundrypro`).

## Jalan (dev)

```bash
# Backend dulu:
cd "D:\project laravel\laundrypro" && php artisan serve --host=0.0.0.0 --port=8000

# App (emulator Android pakai 10.0.2.2; device fisik pakai IP LAN laptop):
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Login demo: `owner@demo.laundrypro.id` / `password`.

## Environment

| APP_ENV | API default |
|---|---|
| dev (default) | `http://127.0.0.1:8000/api/v1` |
| staging | `--dart-define=API_BASE_URL=…` |
| production | wajib `--dart-define=API_BASE_URL=https://…` (tanpa ini build gagal) |

## Arsitektur

`lib/core` (config, network, storage, sync, theme, widgets) +
`lib/features` (auth, dashboard, orders, catalog, customers, pickups, ops, more).
Offline-first: SQLite cache + outbox (`SyncEngine`), server idempoten
(`Idempotency-Key`). Lihat backend `docs/17-OFFLINE-SYNC.md` + `docs/18-FLUTTER.md`.

## Quality gate

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://…
```

Catatan rilis: ganti debug signing dengan keystore sendiri, dan hapus
cleartext exception (`usesCleartextTraffic`, `NSAllowsArbitraryLoads`)
setelah API HTTPS.
