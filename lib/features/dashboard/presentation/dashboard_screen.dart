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

/// Sapaan + peran di atas dashboard.
class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.name, required this.courier});
  final String? name;
  final bool courier;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greet = hour < 11 ? 'Selamat pagi' : hour < 15 ? 'Selamat siang' : hour < 19 ? 'Selamat sore' : 'Selamat malam';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$greet,', style: Theme.of(context).textTheme.bodyMedium),
          Text(name ?? 'Mitra LaundryPro',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          Text(courier ? 'Fokus: tugas pickup & delivery hari ini.' : 'Ringkasan operasional outlet hari ini.',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Angka keuangan ringkas (hero revenue).
class _MoneyTile extends StatelessWidget {
  const _MoneyTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onPrimaryContainer)),
      ],
    );
  }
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
          final ready = (d['ready_pickup'] as num?)?.toInt() ?? 0;
          final lowStock = (d['low_stock_count'] as num?)?.toInt() ?? 0;
          final outstanding = (d['outstanding_idr'] as num?) ?? 0;
          final attention = <Map<String, Object>>[
            if (ready > 0)
              {
                'label': 'Siap diambil',
                'value': '$ready order',
                'icon': Icons.shopping_bag_outlined,
                'tone': Colors.teal,
              },
            if (lowStock > 0)
              {
                'label': 'Stok menipis',
                'value': '$lowStock item',
                'icon': Icons.warning_amber_outlined,
                'tone': Colors.orange,
              },
            if (auth.canSeeMoney && outstanding > 0)
              {
                'label': 'Piutang tertunda',
                'value': idr(outstanding),
                'icon': Icons.account_balance_wallet_outlined,
                'tone': Colors.red,
              },
          ];
          final ops = <Map<String, Object>>[
            {'label': 'Order hari ini', 'value': '${d['orders_today'] ?? 0}', 'icon': Icons.receipt_long_outlined},
            {'label': 'Diproses', 'value': '${d['processing'] ?? 0}', 'icon': Icons.local_laundry_service_outlined},
            {'label': 'Customer', 'value': '${d['customers_total'] ?? 0}', 'icon': Icons.people_outlined},
            {'label': 'Shift buka', 'value': '${d['open_shifts'] ?? 0}', 'icon': Icons.schedule_outlined},
          ];
          return ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              _GreetingHeader(name: auth.name, courier: auth.isCourier),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  if (!auth.isCourier)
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
                    icon: const Icon(Icons.sync_outlined),
                    label: const Text('Sinkronisasi'),
                  ),
                ],
              ),
              if (attention.isNotEmpty) ...[
                const SectionHeader(title: 'Perlu perhatian'),
                for (final a in attention)
                  Card(
                    child: ListTile(
                      leading: Icon(a['icon'] as IconData, color: a['tone'] as Color),
                      title: Text('${a['label']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: Text('${a['value']}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: a['tone'] as Color, fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
              if (auth.canSeeMoney) ...[
                const SectionHeader(title: 'Keuangan bulan ini'),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child: _MoneyTile(
                              label: 'Revenue', value: idr((d['revenue_month'] as num?) ?? 0)),
                        ),
                        Expanded(
                          child: _MoneyTile(
                              label: 'Piutang', value: idr((d['outstanding_idr'] as num?) ?? 0)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SectionHeader(title: 'Operasional'),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.7,
                  crossAxisSpacing: AppSpace.sm,
                  mainAxisSpacing: AppSpace.sm,
                ),
                itemCount: ops.length,
                itemBuilder: (_, i) {
                  final c = ops[i];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(c['icon'] as IconData,
                              size: 22, color: Theme.of(context).colorScheme.primary),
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
