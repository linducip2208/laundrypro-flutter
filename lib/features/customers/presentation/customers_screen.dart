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

  Future<void> _addDialog() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Customer baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. HP', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama & HP wajib diisi.')));
      return;
    }
    try {
      final repo = context.read<CatalogRepository>();
      await repo.createCustomer({'name': name.text.trim(), 'phone': phone.text.trim()});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer ditambahkan.')));
        setState(() => _future = _load(_search.text.trim()));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — tambah customer butuh koneksi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDialog,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Customer'),
      ),
      body: Column(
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
                    separatorBuilder: (_, _) => const Divider(height: 1),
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
      ),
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
  late Future<_CustomerFull> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_CustomerFull> _load() async {
    final id = (widget.customer['id'] as num).toInt();
    final repo = context.read<CatalogRepository>();
    Map<String, dynamic>? detail;
    Map<String, dynamic>? wallet;
    Map<String, dynamic>? loyalty;
    try {
      detail = await repo.customerDetail(id);
    } on NetworkException {
      detail = null;
    }
    try {
      wallet = await repo.wallet(id);
    } on NetworkException {
      wallet = null;
    }
    try {
      loyalty = await repo.loyalty(id);
    } on NetworkException {
      loyalty = null;
    } on ApiException {
      loyalty = null;
    }
    return _CustomerFull(detail, wallet, loyalty);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _editDialog(Map<String, dynamic> c) async {
    final name = TextEditingController(text: '${c['name'] ?? ''}');
    final phone = TextEditingController(text: '${c['phone'] ?? ''}');
    final email = TextEditingController(text: '${c['email'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah customer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. HP', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (opsional)', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    try {
      final repo = context.read<CatalogRepository>();
      await repo.updateCustomer((c['id'] as num).toInt(), {
        'name': name.text.trim(),
        'phone': phone.text.trim(),
        if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer diperbarui.')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — ubah customer butuh koneksi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Scaffold(
      appBar: AppBar(
        title: Text('${c['name'] ?? 'Customer'}'),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Ubah', onPressed: () => _editDialog(c)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<_CustomerFull>(
          future: _future,
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const LoadingState();
            }
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat.',
                offline: snap.error is NetworkException,
                onRetry: () async => _reload(),
              );
            }
            final full = snap.data!;
            final detail = full.detail ?? c;
            final orders = (detail['orders'] as List?) ?? [];
            final w = full.wallet;
            final loy = full.loyalty;
            final tx = (w?['transactions'] as List?) ?? [];
            final lhist = (loy?['history'] as List?) ?? [];
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    title: Text('${detail['name'] ?? '-'}'),
                    subtitle: Text('${detail['phone'] ?? ''}${detail['email'] != null ? '\n${detail['email']}' : ''}\nLoyalty: ${detail['loyalty_points'] ?? loy?['loyalty_points'] ?? 0} pts'),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Riwayat order (${orders.length})', style: Theme.of(context).textTheme.titleSmall),
                for (final o in orders.take(10))
                  ListTile(
                    dense: true,
                    title: Text('${(o as Map)['order_no'] ?? '#${o['id']}'} • ${o['status'] ?? ''}'),
                    trailing: Text(idr(((o)['total_idr'] as num?) ?? 0)),
                  ),
                if (orders.isEmpty) const Text('Belum ada order.', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                Text('Wallet', style: Theme.of(context).textTheme.titleSmall),
                if (w == null)
                  const Card(child: ListTile(title: Text('Wallet offline — butuh koneksi.')))
                else ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.account_balance_wallet),
                      title: Text(idr((w['balance_idr'] as num?) ?? 0)),
                      subtitle: Text('Topup ${idr((w['total_topup_idr'] as num?) ?? 0)} • Terpakai ${idr((w['total_spent_idr'] as num?) ?? 0)}'),
                    ),
                  ),
                  for (final t in tx)
                    ListTile(
                      dense: true,
                      title: Text('${(t as Map)['type'] ?? ''} • ${(t)['notes'] ?? ''}'),
                      trailing: Text(idr(((t)['amount_idr'] as num?) ?? 0)),
                    ),
                ],
                const SizedBox(height: 8),
                Text('Loyalty', style: Theme.of(context).textTheme.titleSmall),
                if (loy == null)
                  const Card(child: ListTile(title: Text('Loyalty offline / belum tersedia.')))
                else ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.stars_outlined),
                      title: Text('${loy['loyalty_points'] ?? 0} pts'),
                      subtitle: Text('Tier: ${loy['tier'] is Map ? loy['tier']['name'] ?? '-' : '-'}'),
                    ),
                  ),
                  for (final h in lhist)
                    ListTile(
                      dense: true,
                      title: Text('${(h as Map)['type'] ?? ''} • ${(h)['reason'] ?? (h)['notes'] ?? ''}'),
                      trailing: Text('${(h)['points'] ?? 0}'),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CustomerFull {
  _CustomerFull(this.detail, this.wallet, this.loyalty);
  final Map<String, dynamic>? detail;
  final Map<String, dynamic>? wallet;
  final Map<String, dynamic>? loyalty;
}
