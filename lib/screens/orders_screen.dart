import 'package:flutter/material.dart';

import '../services/api_client.dart';

const _statusFlow = ['received', 'washing', 'drying', 'ironing', 'ready', 'delivered'];

/// Daftar + detail + update status order (owner/manager/cashier).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.orders();
  }

  void _reload() => setState(() => _future = widget.api.orders());

  Future<void> _advance(Map item) async {
    final cur = item['status']?.toString() ?? '';
    final i = _statusFlow.indexOf(cur);
    final next = i >= 0 && i + 1 < _statusFlow.length ? _statusFlow[i + 1] : null;
    if (next == null) return;
    try {
      final id = (item['id'] as num).toInt();
      await widget.api.updateOrderStatus(id, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Status → $next')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final msg = snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat order.';
            return Center(child: Text(msg));
          }
          final list = snap.data ?? [];
          if (list.isEmpty) return const Center(child: Text('Belum ada order.'));
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final o = Map<String, dynamic>.from(list[i] as Map);
              return ListTile(
                title: Text(o['order_no']?.toString() ?? '#${o['id']}'),
                subtitle: Text('Status: ${o['status'] ?? '-'} • Total: Rp${o['total_idr'] ?? '-'}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _advance(o),
              );
            },
          );
        },
      ),
    );
  }
}
