import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/storage/local_db.dart';
import '../../../core/sync/sync_engine.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../ops/presentation/master_screens.dart';
import '../../ops/presentation/ops_screens.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

/// Menu "Lainnya": dashboard, master data, operasional, profil.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final sync = context.watch<SyncEngine>();
    final staff = !auth.isCourier;
    final items = <Map<String, Object>>[
      {'t': 'Dashboard', 'i': Icons.dashboard_outlined, 'w': const DashboardScreen()},
      if (staff) ...[
        {'t': 'Outlet', 'i': Icons.store_outlined, 'w': const OutletsScreen()},
        {'t': 'Layanan', 'i': Icons.price_change_outlined, 'w': const ServicesScreen()},
        {'t': 'Shift kasir', 'i': Icons.schedule_outlined, 'w': const ShiftsScreen()},
        {'t': 'Inventory', 'i': Icons.inventory_2_outlined, 'w': const InventoryScreen()},
      ],
      if (auth.canSeeMoney) ...[
        {'t': 'Laporan', 'i': Icons.bar_chart_outlined, 'w': const ReportsScreen()},
        {'t': 'Notifikasi', 'i': Icons.notifications_outlined, 'w': const NotificationsScreen()},
      ],
      {
        't': 'Sinkronisasi${sync.pending > 0 ? ' (${sync.pending})' : ''}',
        'i': Icons.sync_outlined,
        'w': const SyncCenterScreen()
      },
      {'t': 'Profil & Pengaturan', 'i': Icons.person_outline, 'w': const ProfileScreen()},
    ];
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => ListTile(
        leading: Icon(items[i]['i'] as IconData),
        title: Text(items[i]['t'] as String),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => items[i]['w'] as Widget),
        ),
      ),
    );
  }
}

/// Pusat sinkronisasi: antrean outbox + sync manual + error terakhir + daftar item.
class SyncCenterScreen extends StatefulWidget {
  const SyncCenterScreen({super.key});

  @override
  State<SyncCenterScreen> createState() => _SyncCenterScreenState();
}

class _SyncCenterScreenState extends State<SyncCenterScreen> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _future = LocalDb.instance.pending(limit: 50);
  }

  void _reload() => setState(() => _future = LocalDb.instance.pending(limit: 50));

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncEngine>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sinkronisasi'),
        actions: [
          TextButton(
            onPressed: sync.syncing
                ? null
                : () async {
                    await LocalDb.instance.clearDead();
                    await sync.refreshPending();
                    _reload();
                  },
            child: const Text('Hapus gagal'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await sync.sync();
          _reload();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: sync.syncing
                    ? const SizedBox.square(
                        dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_upload_outlined),
                title: Text(sync.syncing ? 'Menyinkronkan…' : 'Antrean: ${sync.pending}'),
                subtitle: sync.lastError != null ? Text('Terakhir: ${sync.lastError}') : null,
                trailing: FilledButton.tonal(
                  onPressed: sync.syncing
                      ? null
                      : () async {
                          await sync.sync();
                          _reload();
                        },
                  child: const Text('Sync sekarang'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Perubahan offline (buat order, update status, pembayaran, pickup) '
              'antri di sini dan terkirim otomatis saat online. Server idempoten — '
              'retry tidak menggandakan data.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data ?? [];
                if (list.isEmpty) return const Text('Antrean kosong — semua sudah sync.');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Detail antrean (${list.length})', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    for (final it in list)
                      Card(
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            '${it['status']}' == 'dead' ? Icons.error_outline : Icons.pending_outlined,
                          ),
                          title: Text('${it['op']} • ${it['entity']} #${it['entity_local_id'] ?? ''}'),
                          subtitle: Text(
                              'attempts: ${it['attempts']} • ${it['last_error'] ?? 'menunggu sync'}\nkey: ${it['idempotency_key']}'),
                          trailing: IconButton(
                            tooltip: 'Hapus',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await LocalDb.instance.deleteById(it['id'] as int);
                              await sync.refreshPending();
                              _reload();
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
