import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../data/orders_repository.dart';
import 'order_detail_screen.dart';

/// Daftar order: search (debounce), filter status, pull-refresh, pagination
/// sederhana (50 terbaru + cache), badge pending-sync.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String? _status;
  String _query = '';
  late Future<List<Map<String, dynamic>>> _future;

  static const statuses = ['received', 'washing', 'drying', 'ironing', 'packing', 'ready', 'delivered', 'completed'];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() {
    return context.read<OrdersRepository>().list(status: _status, search: _query.isEmpty ? null : _query);
  }

  void _reload() => setState(() => _future = _load());

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      setState(() {
        _query = v.trim();
        _future = _load();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final offline = !context.watch<ConnectivityService>().online;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
              labelText: 'Cari no. order / nama',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: _onSearch,
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Semua'),
                selected: _status == null,
                onSelected: (_) => setState(() {
                  _status = null;
                  _future = _load();
                }),
              ),
              const SizedBox(width: 6),
              for (final s in statuses)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(s),
                    selected: _status == s,
                    onSelected: (_) => setState(() {
                      _status = s;
                      _future = _load();
                    }),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _reload(),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const LoadingState(message: 'Memuat order…');
                }
                if (snap.hasError) {
                  final e = snap.error;
                  return ErrorState(
                    message: e is ApiException ? e.message : 'Gagal memuat order.',
                    offline: e is NetworkException || offline,
                    onRetry: () async => _reload(),
                  );
                }
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const EmptyState(message: 'Belum ada order.');
                }
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final o = list[i];
                    return ListTile(
                      title: Row(
                        children: [
                          Expanded(child: Text('${o['order_no'] ?? '#${o['id']}'}')),
                          if (o['pendingSync'] == true)
                            const Icon(Icons.cloud_upload_outlined, size: 16),
                        ],
                      ),
                      subtitle: Text(
                          '${o['customer'] is Map ? o['customer']['name'] ?? '' : ''} • ${idr((o['total_idr'] as num?) ?? 0)}'),
                      trailing: StatusBadge(status: '${o['status'] ?? '-'}'),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => OrderDetailScreen(orderId: (o['id'] as num).toInt()),
                        ));
                        _reload();
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
