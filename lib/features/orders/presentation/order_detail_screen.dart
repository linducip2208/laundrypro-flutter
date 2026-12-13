import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../catalog/data/catalog_repository.dart';
import '../data/orders_repository.dart';

const _flowMap = {
  'received': ['washing', 'cancelled'],
  'washing': ['drying', 'cancelled'],
  'drying': ['ironing', 'cancelled'],
  'ironing': ['quality_control', 'packing', 'cancelled'],
  'quality_control': ['packing', 'cancelled'],
  'packing': ['ready', 'cancelled'],
  'ready': ['delivered', 'completed', 'cancelled'],
  'delivered': ['completed'],
  'completed': <String>[],
  'cancelled': <String>[],
};
const _payMethods = ['cash', 'transfer', 'qris', 'ewallet', 'card', 'deposit'];

/// Detail order: item, status history, pembayaran + catat bayar, majukan status.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Future<_Detail> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Detail> _load() async {
    final repo = context.read<OrdersRepository>();
    final order = await repo.detail(widget.orderId);
    List<Map<String, dynamic>> payments = [];
    try {
      payments = await repo.payments(widget.orderId);
    } on NetworkException {
      payments = [];
    }
    return _Detail(order, payments);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _advance(String next) async {
    try {
      await context.read<OrdersRepository>().updateStatus(widget.orderId, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Status → $next')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Offline — status antre sync.')));
        _reload();
      }
    }
  }

  Future<void> _receiptDialog() async {
    try {
      final data = await context.read<CatalogRepository>().receipt(widget.orderId);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Struk ${data['order_no'] ?? ''}'),
          content: SingleChildScrollView(
            child: Text(
              '${(data['outlet'] is Map ? data['outlet']['name'] : '') ?? ''}\n'
              'Total ${idr((data['total_idr'] as num?) ?? 0)}\n'
              'Bayar ${idr((data['paid_idr'] as num?) ?? 0)}\n'
              'Sisa ${idr((data['outstanding_idr'] as num?) ?? 0)}\n'
              'Status ${data['status'] ?? ''} • ${data['payment_status'] ?? ''}',
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — struk butuh koneksi.')));
    }
  }

  Future<void> _payDialog(int outstanding) async {
    String method = 'cash';
    final amount = TextEditingController(text: '$outstanding');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat pembayaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: method,
              items: [for (final m in _payMethods) DropdownMenuItem(value: m, child: Text(m))],
              onChanged: (v) => method = v ?? 'cash',
              decoration: const InputDecoration(labelText: 'Metode'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Nominal (Rp)', border: OutlineInputBorder()),
            ),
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
      final repo = context.read<OrdersRepository>();
      await repo.recordPayment(widget.orderId, {
        'method': method,
        'amount_idr': int.tryParse(amount.text) ?? 0,
        'reference': 'FL-${DateTime.now().millisecondsSinceEpoch}',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pembayaran tercatat.')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Offline — pembayaran antre sync.')));
        _reload();
      }
    }
  }

  Future<void> _cancelOrder() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan order?'),
        content: const Text('Order yang dibatalkan tidak bisa diproses lagi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tidak')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, batalkan')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    try {
      final repo = context.read<OrdersRepository>();
      await repo.cancel(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order dibatalkan.')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — pembatalan antre sync.')));
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail order')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<_Detail>(
          future: _future,
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const LoadingState(message: 'Memuat order…');
            }
            if (snap.hasError) {
              final e = snap.error;
              return ErrorState(
                message: e is ApiException ? e.message : 'Gagal memuat order.',
                offline: e is NetworkException,
                onRetry: () async => _reload(),
              );
            }
            final o = snap.data!.order;
            final payments = snap.data!.payments;
            final total = (o['total_idr'] as num?)?.toInt() ?? 0;
            final paid = (o['paid_idr'] as num?)?.toInt() ?? 0;
            final outstanding = total - paid;
            final items = (o['items'] as List?) ?? [];
            final history = (o['status_history'] as List?) ?? (o['statusHistory'] as List?) ?? [];
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    title: Text('${o['order_no'] ?? ''}'),
                    subtitle: Text(
                        'Subtotal ${idr(o['subtotal_idr'])} • Diskon ${idr(o['discount_idr'])} • Total ${idr(total)}\nTerbayar ${idr(paid)} • Sisa ${idr(outstanding)}'),
                    trailing: StatusBadge(status: '${o['status'] ?? '-'}'),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Item (${items.length})', style: Theme.of(context).textTheme.titleSmall),
                for (final it in items)
                  ListTile(
                    dense: true,
                    title: Text('${_serviceName(it)} × ${it is Map ? it['qty'] ?? '' : ''}'),
                    trailing: Text(idr(it is Map ? (it['line_total_idr'] as num?) ?? 0 : 0)),
                  ),
                const SizedBox(height: 8),
                Text('Pembayaran (${payments.length})', style: Theme.of(context).textTheme.titleSmall),
                for (final p in payments)
                  ListTile(
                    dense: true,
                    title: Text('${p['method'] ?? ''} • ${p['status'] ?? ''}'),
                    trailing: Text(idr((p['amount_idr'] as num?) ?? 0)),
                  ),
                if (history.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Riwayat status', style: Theme.of(context).textTheme.titleSmall),
                  for (final h in history)
                    ListTile(
                      dense: true,
                      title: Text('${(h as Map)['from_status'] ?? '-'} → ${h['to_status'] ?? '-'}'),
                      subtitle: Text('${h['created_at'] ?? ''}'),
                    ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: outstanding > 0 ? () => _payDialog(outstanding) : null,
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Bayar'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _receiptDialog,
                        icon: const Icon(Icons.receipt_outlined),
                        label: const Text('Struk'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Builder(builder: (_) {
                  final cur = '${o['status'] ?? ''}';
                  final nexts = _flowMap[cur] ?? const <String>[];
                  if (nexts.isEmpty) return const SizedBox.shrink();
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final n in nexts)
                        FilledButton.tonalIcon(
                          onPressed: () => n == 'cancelled' ? _cancelOrder() : _advance(n),
                          icon: Icon(n == 'cancelled' ? Icons.cancel_outlined : Icons.arrow_forward),
                          label: Text(n),
                        ),
                    ],
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Detail {
  _Detail(this.order, this.payments);

  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> payments;
}

String _serviceName(dynamic it) {
  if (it is Map && it['service'] is Map) return '${(it['service'] as Map)['name'] ?? 'Item'}';
  return 'Item';
}
