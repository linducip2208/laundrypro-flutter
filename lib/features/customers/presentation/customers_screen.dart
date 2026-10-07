import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../catalog/data/catalog_repository.dart';

/// Daftar customer + detail (riwayat, wallet, loyalty).
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load('');
  }

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load(String q) =>
      context.read<CatalogRepository>().customers(search: q);

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _future = _load(v.trim())));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
              labelText: 'Cari nama / HP',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: _onSearch,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => setState(() => _future = _load(_search.text.trim())),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const LoadingState();
                }
                if (snap.hasError) {
                  final e = snap.error;
                  return ErrorState(
                    message: e is ApiException ? e.message : 'Gagal memuat customer.',
                    offline: e is NetworkException,
                    onRetry: () async => setState(() => _future = _load(_search.text.trim())),
                  );
                }
                final list = snap.data ?? [];
                if (list.isEmpty) return const EmptyState(message: 'Tidak ada customer.');
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final c = list[i];
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text('${c['name'] ?? '-'}'),
                      subtitle: Text('${c['phone'] ?? ''} • ${c['total_orders'] ?? 0} order'),
                      trailing: (c['loyalty_points'] as num?) != null
                          ? Chip(label: Text('${c['loyalty_points']} pts'), visualDensity: VisualDensity.compact)
                          : null,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => CustomerDetailScreen(customer: c),
                      )),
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

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customer});

  final Map<String, dynamic> customer;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late Future<Map<String, dynamic>?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>?> _load() async {
    try {
      return await context.read<CatalogRepository>().wallet((widget.customer['id'] as num).toInt());
    } on NetworkException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Scaffold(
      appBar: AppBar(title: Text('${c['name'] ?? 'Customer'}')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: ListTile(
              title: Text('${c['name'] ?? '-'}'),
              subtitle: Text('${c['phone'] ?? ''}\nLoyalty: ${c['loyalty_points'] ?? 0} pts'),
            ),
          ),
          const SizedBox(height: 8),
          Text('Wallet', style: Theme.of(context).textTheme.titleSmall),
          FutureBuilder<Map<String, dynamic>?>(
            future: _future,
            builder: (ctx, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const LoadingState();
              }
              final w = snap.data;
              if (w == null) {
                return const Card(child: ListTile(title: Text('Wallet offline — butuh koneksi.')));
              }
              final tx = (w['transactions'] as List?) ?? [];
              return Column(
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.account_balance_wallet),
                      title: Text(idr((w['balance_idr'] as num?) ?? 0)),
                      subtitle: const Text('Saldo wallet'),
                    ),
                  ),
                  for (final t in tx)
                    ListTile(
                      dense: true,
                      title: Text('${(t as Map)['type'] ?? ''} • ${(t)['notes'] ?? ''}'),
                      trailing: Text(idr(((t)['amount_idr'] as num?) ?? 0)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
