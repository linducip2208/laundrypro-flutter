import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../catalog/data/catalog_repository.dart';

Future<List<Map<String, dynamic>>> _getList(ApiClient api, String path) async {
  final res = await api.get(path);
  if (res is Map && res['data'] is List) {
    return (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
  if (res is List) return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  return [];
}

/// Daftar outlet tenant.
class OutletsScreen extends StatefulWidget {
  const OutletsScreen({super.key});

  @override
  State<OutletsScreen> createState() => _OutletsScreenState();
}

class _OutletsScreenState extends State<OutletsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _getList(context.read<ApiClient>(), '/outlets');
  }

  void _reload() => setState(() => _future = _getList(context.read<ApiClient>(), '/outlets'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Outlet')),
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
            if (list.isEmpty) return const EmptyState(message: 'Belum ada outlet.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                leading: const Icon(Icons.store_outlined),
                title: Text('${list[i]['name']}'),
                subtitle: Text('${list[i]['city'] ?? ''} • ${list[i]['phone'] ?? ''}'),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Daftar layanan + harga (cache offline via repository).
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<CatalogRepository>().services();
  }

  void _reload() => setState(() => _future = context.read<CatalogRepository>().services());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Layanan')),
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
            if (list.isEmpty) return const EmptyState(message: 'Belum ada layanan.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                leading: const Icon(Icons.local_laundry_service_outlined),
                title: Text('${list[i]['name']}'),
                subtitle: Text('${list[i]['unit'] ?? ''}'),
                trailing: Text(idr((list[i]['price_idr'] ?? list[i]['default_price_idr'] as num?) ?? 0)),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Inventory: stok + filter menipis.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _lowOnly = false;
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load(_lowOnly);
  }

  Future<List<Map<String, dynamic>>> _load(bool lowOnly) async {
    final res = await context.read<ApiClient>().get('/inventory', query: {
      if (lowOnly) 'low_stock': '1',
      'per_page': '50',
    });
    final m = Map<String, dynamic>.from(res as Map);
    return ((m['data'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  void _reload() => setState(() => _future = _load(_lowOnly));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          FilterChip(
            label: const Text('Menipis'),
            selected: _lowOnly,
            onSelected: (v) => setState(() {
              _lowOnly = v;
              _future = _load(_lowOnly);
            }),
          ),
          const SizedBox(width: 8),
        ],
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
            if (list.isEmpty) return const EmptyState(message: 'Stok aman / belum ada item.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = list[i];
                final stock = (it['current_stock'] as num?)?.toDouble() ?? 0;
                final min = (it['reorder_threshold'] as num?)?.toDouble() ?? 0;
                final low = stock <= min;
                return ListTile(
                  leading: Icon(Icons.inventory_2_outlined,
                      color: low ? Theme.of(context).colorScheme.error : null),
                  title: Text('${it['name']}'),
                  subtitle: Text('${it['outlet'] is Map ? it['outlet']['name'] ?? '' : ''}'),
                  trailing: Text('$stock ${it['unit'] ?? ''}',
                      style: TextStyle(
                          color: low ? Theme.of(context).colorScheme.error : null,
                          fontWeight: FontWeight.bold)),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
