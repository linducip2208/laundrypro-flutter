import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../more/presentation/more_screen.dart';
import '../../orders/presentation/create_order_screen.dart';

/// Dashboard operasional (PH24): metrik nyata + quick actions.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final res = await context.read<ApiClient>().get('/dashboard');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingState(message: 'Memuat dashboard…');
          }
          if (snap.hasError) {
            final e = snap.error;
            final offline = e is NetworkException;
            return ErrorState(
              message: e is ApiException ? e.message : 'Gagal memuat dashboard.',
              offline: offline,
              onRetry: () async => _reload(),
            );
          }
          final d = snap.data!;
          final cards = <Map<String, Object>>[
            {'label': 'Order hari ini', 'value': '${d['orders_today'] ?? 0}', 'icon': Icons.receipt_long},
            {'label': 'Diproses', 'value': '${d['processing'] ?? 0}', 'icon': Icons.local_laundry_service},
            {'label': 'Siap diambil', 'value': '${d['ready_pickup'] ?? 0}', 'icon': Icons.shopping_bag_outlined},
            {'label': 'Customer', 'value': '${d['customers_total'] ?? 0}', 'icon': Icons.people},
            {'label': 'Stok menipis', 'value': '${d['low_stock_count'] ?? 0}', 'icon': Icons.warning_amber},
            {'label': 'Shift buka', 'value': '${d['open_shifts'] ?? 0}', 'icon': Icons.schedule},
            if (auth.canSeeMoney) ...[
              {'label': 'Revenue bulan ini', 'value': idr((d['revenue_month'] as num?) ?? 0), 'icon': Icons.trending_up},
              {'label': 'Piutang', 'value': idr((d['outstanding_idr'] as num?) ?? 0), 'icon': Icons.account_balance_wallet},
            ],
          ];
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Order Baru'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SyncCenterScreen()),
                    ),
                    icon: const Icon(Icons.sync),
                    label: const Text('Sync'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.6,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: cards.length,
                itemBuilder: (_, i) {
                  final c = cards[i];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(c['icon'] as IconData, size: 22),
                          const SizedBox(height: 6),
                          Text('${c['value']}',
                              style: Theme.of(context).textTheme.titleLarge),
                          Text('${c['label']}', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
