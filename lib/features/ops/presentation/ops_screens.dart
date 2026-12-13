import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../catalog/data/catalog_repository.dart';

/// Shift kasir: daftar + buka + tutup dengan variance.
class ShiftsScreen extends StatefulWidget {
  const ShiftsScreen({super.key});

  @override
  State<ShiftsScreen> createState() => _ShiftsScreenState();
}

class _ShiftsScreenState extends State<ShiftsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await context.read<ApiClient>().get('/shifts', query: {'per_page': '20'});
    final m = Map<String, dynamic>.from(res as Map);
    return ((m['data'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _closeDialog(Map<String, dynamic> s) async {
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tutup shift'),
        content: TextField(
          controller: amount,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Saldo akhir kas (Rp)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tutup')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    final api = context.read<ApiClient>();
    try {
      final res = await api.post(
          '/shifts/${s['id']}/close', body: {'closing_balance_idr': int.tryParse(amount.text) ?? 0});
      final variance = (res as Map)['data'] is Map ? (res['data'] as Map)['variance'] : 0;
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Shift ditutup. Selisih ${idr((variance as num?) ?? 0)}')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — tutup shift butuh koneksi.')));
    }
  }

  Future<void> _openDialog() async {
    List<Map<String, dynamic>> list = [];
    try {
      list = await context.read<CatalogRepository>().outlets();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — buka shift butuh koneksi + cache outlet.')));
      return;
    }
    if (!mounted || list.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada outlet.')));
      return;
    }
    int outletId = (list.first['id'] as num).toInt();
    final amount = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka shift'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: outletId,
              items: [for (final o in list) DropdownMenuItem(value: (o['id'] as num).toInt(), child: Text('${o['name']}'))],
              onChanged: (v) => outletId = v ?? outletId,
              decoration: const InputDecoration(labelText: 'Outlet'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Saldo awal (Rp)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Buka')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    final api = context.read<ApiClient>();
    try {
      await api.post('/shifts/open',
          body: {'outlet_id': outletId, 'opening_balance_idr': int.tryParse(amount.text) ?? 0});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shift dibuka.')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — buka shift butuh koneksi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shift kasir')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openDialog,
        icon: const Icon(Icons.play_arrow),
        label: const Text('Buka shift'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const LoadingState();
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat.',
                offline: snap.error is NetworkException,
                onRetry: () async => _reload(),
              );
            }
            final list = snap.data ?? [];
            if (list.isEmpty) return const EmptyState(message: 'Belum ada shift.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final s = list[i];
                final open = s['status'] == 'open';
                return ListTile(
                  leading: Icon(open ? Icons.timer_outlined : Icons.timer_off_outlined),
                  title: Text('${s['outlet'] is Map ? s['outlet']['name'] ?? '' : ''} • ${s['status']}'),
                  subtitle: Text('Awal ${idr((s['opening_balance_idr'] as num?) ?? 0)}'),
                  trailing: open
                      ? FilledButton.tonal(onPressed: () => _closeDialog(s), child: const Text('Tutup'))
                      : null,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Laporan ringkasan periode + filter tanggal.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime? _from;
  DateTime? _to;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  String _fmt(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> _load() async {
    final res = await context.read<ApiClient>().get('/reports/summary', query: {
      if (_from != null) 'from': _fmt(_from!),
      if (_to != null) 'to': _fmt(_to!),
    });
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _pick(bool isFrom) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? (_from ?? now) : (_to ?? now),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pick(true),
                    icon: const Icon(Icons.date_range),
                    label: Text(_from == null ? 'Dari' : _fmt(_from!)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pick(false),
                    icon: const Icon(Icons.date_range),
                    label: Text(_to == null ? 'Sampai' : _fmt(_to!)),
                  ),
                ),
                IconButton(
                  tooltip: 'Reset',
                  onPressed: (_from == null && _to == null)
                      ? null
                      : () => setState(() {
                            _from = null;
                            _to = null;
                            _future = _load();
                          }),
                  icon: const Icon(Icons.clear),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _reload(),
              child: FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (ctx, snap) {
                  if (snap.connectionState == ConnectionState.waiting) return const LoadingState();
                  if (snap.hasError) {
                    return ErrorState(
                      message: snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat.',
                      offline: snap.error is NetworkException,
                      onRetry: () async => _reload(),
                    );
                  }
                  final d = snap.data!;
                  final byStatus = Map<String, dynamic>.from(d['by_status'] ?? {});
                  final byMethod = Map<String, dynamic>.from(d['by_payment_method'] ?? {});
                  final top = (d['top_services'] as List?) ?? [];
                  return ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Card(
                        child: ListTile(
                          title: Text(idr((d['revenue_idr'] as num?) ?? 0)),
                          subtitle: Text(
                              'Revenue • ${d['period']?['from'] ?? ''} s/d ${d['period']?['to'] ?? ''}\n${d['orders'] ?? 0} order • Piutang ${idr((d['outstanding_idr'] as num?) ?? 0)}'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Per status', style: Theme.of(ctx).textTheme.titleSmall),
                      for (final e in byStatus.entries) ListTile(dense: true, title: Text(e.key), trailing: Text('${e.value}')),
                      const SizedBox(height: 8),
                      Text('Per metode bayar', style: Theme.of(ctx).textTheme.titleSmall),
                      for (final e in byMethod.entries)
                        ListTile(dense: true, title: Text(e.key), trailing: Text(idr((e.value as num?) ?? 0))),
                      const SizedBox(height: 8),
                      Text('Top layanan', style: Theme.of(ctx).textTheme.titleSmall),
                      for (final t in top)
                        ListTile(
                          dense: true,
                          title: Text('${(t as Map)['service'] is Map ? (t['service'] as Map)['name'] ?? '' : ''}'),
                          trailing: Text(idr(((t)['t'] as num?) ?? 0)),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Riwayat notifikasi outbound + detail.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await context.read<ApiClient>().get('/notifications', query: {'per_page': '30'});
    final m = Map<String, dynamic>.from(res as Map);
    return ((m['data'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  void _reload() => setState(() => _future = _load());

  void _detail(Map<String, dynamic> n) {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${n['template_key'] ?? 'Notifikasi'}', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('Channel: ${n['channel'] ?? '-'} → ${n['recipient'] ?? '-'}'),
              Text('Status: ${n['status'] ?? '-'}'),
              const SizedBox(height: 8),
              Text('${n['message'] ?? n['body'] ?? '-'}'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const LoadingState();
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat.',
                offline: snap.error is NetworkException,
                onRetry: () async => _reload(),
              );
            }
            final list = snap.data ?? [];
            if (list.isEmpty) return const EmptyState(message: 'Belum ada notifikasi.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: Text('${list[i]['channel'] ?? ''} → ${list[i]['recipient'] ?? ''}'),
                subtitle: Text('${list[i]['template_key'] ?? ''}'),
                trailing: StatusBadge(status: '${list[i]['status'] ?? ''}'),
                onTap: () => _detail(list[i]),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Profil & pengaturan: sesi, environment, cache, tentang, bantuan.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Profil & Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(auth.name ?? '-'),
              subtitle: Text('Role: ${auth.role ?? '-'}'),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.refresh_outlined),
            title: const Text('Refresh profil'),
            onTap: () async {
              try {
                await auth.refreshProfile();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Profil diperbarui.')));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Gagal: $e')));
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('Bantuan'),
            subtitle: const Text('Order: buat via tombol Order Baru. Offline: perubahan antre di Sinkronisasi.'),
            onTap: () => showDialog(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Bantuan'),
                content: const Text(
                    '1. Buat order via tombol Order Baru.\n2. Saat offline, order/status/pembayaran antre otomatis.\n3. Buka Sinkronisasi untuk kirim manual.\n4. Lacak cucian bisa tanpa login dari halaman masuk.\n5. Hubungi admin jika 401 berulang (token dicabut).'),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Tentang'),
            subtitle: const Text('LaundryPro Mobile v1.0 • Laravel API + Sanctum'),
            onTap: () => showDialog(
              context: context,
              builder: (c) => const AlertDialog(
                title: Text('Tentang'),
                content: Text('LaundryPro Mobile v1.0\nBackend: Laravel + Sanctum\nOffline-first: SQLite + Outbox + Idempotency-Key'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => auth.logout(),
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
            ),
          ),
        ],
      ),
    );
  }
}
