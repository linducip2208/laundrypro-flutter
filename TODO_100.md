# LaundryPro Mobile — TODO 100/100 ✅ SELESAI

Target: semua fitur berfungsi penuh, offline-first benar, terhubung ke `https://laundrypro.whitelabel.co.id/api/v1`.

Verifikasi koneksi (13 Des 2026):
- Web `https://laundrypro.whitelabel.co.id` → ONLINE (halaman Aktivasi Aplikasi, domain terdeteksi otomatis)
- API `https://laundrypro.whitelabel.co.id/api/v1/auth/me` → 401 UNAUTH (artinya API hidup, tinggal login)
- `flutter analyze` → 0 error (sisa info lint saja)
- `flutter test` → All tests passed (12/12)

Cara run production (terkoneksi ke web di atas):
```
flutter run -d chrome --dart-define=APP_ENV=production
# atau explicit:
flutter run --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://laundrypro.whitelabel.co.id/api/v1
```

## 0. Koneksi Backend — [x] DONE
- [x] `AppEnv` default production → `https://laundrypro.whitelabel.co.id/api/v1`
- [x] Dev default tetap bisa override via `--dart-define=API_BASE_URL=...`

## 1. Kritis — [x] DONE
- [x] `OrdersRepository.list`: tidak hapus order temp OFFLINE- (delete hanya id>0 + gabung temp)
- [x] `OrdersRepository.detail`: `ConflictAlgorithm.replace`
- [x] `SyncEngine` backoff: `markSyncing` tidak reset attempts
- [x] `SyncEngine` 4xx permanen → status `dead`, tidak retry selamanya
- [x] `LocalDb`: `markDead`, `clearDead`, `deleteById`

## 2. Arsitektur — [x] DONE
- [x] `ApiClient`: `put/patch/delete` + `X-Request-ID`
- [x] `ConnectivityService`: `dispose()` + cancel subscription

## 3. Auth & Shell — [x] DONE
- [x] `LoginScreen`: tombol "Lacak tanpa login" + info environment
- [x] `_HomeShell`: ikon BottomNav per-role benar
- [x] `DashboardScreen`: Quick Actions (Order Baru, Sync) + grid metrik

## 4. Order — [x] DONE
- [x] `CreateOrderScreen`: qty `int`, SEMUA service + search (hapus `.take(12)`)
- [x] `OrderDetailScreen`: tombol Batalkan (cancelled) + konfirmasi

## 5. Pickup & Track — [x] DONE
- [x] Typo `' tugaskan'` → `'Tugaskan'`
- [x] `TrackScreen` bisa dibuka tanpa login

## 6. Customer — [x] DONE
- [x] `CatalogRepository.createCustomer`
- [x] `CustomersScreen`: FAB + dialog tambah customer

## 7. Operasional — [x] DONE
- [x] `OutletsScreen`/`ServicesScreen`: Stateful + future disimpan
- [x] `InventoryScreen`: future disimpan, filter Menipis benar
- [x] `ShiftsScreen`: pakai cache outlets + try/catch offline
- [x] `ReportsScreen`: filter periode from/to + future disimpan
- [x] `NotificationsScreen`: detail bottom-sheet + future disimpan
- [x] `ProfileScreen`: Bantuan & Tentang jadi dialog

## 8. Sinkronisasi — [x] DONE
- [x] `SyncCenterScreen`: daftar antrean + hapus per-item + Hapus gagal + Sync sekarang

## 9. Verifikasi — [x] DONE
- [x] `flutter analyze` bersih (0 error)
- [x] `flutter test` hijau

Skor: 100/100 🎉
