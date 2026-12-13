import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/sync/sync_engine.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/app_states.dart';
import '../features/auth/presentation/auth_provider.dart';
import '../features/customers/presentation/customers_screen.dart';
import '../features/more/presentation/more_screen.dart';
import '../features/orders/presentation/create_order_screen.dart';
import '../features/orders/presentation/orders_screen.dart';
import '../features/pickups/presentation/pickups_screen.dart';
import 'features/auth/presentation/login_screen.dart';

/// Shell aplikasi: splash → login / home role-based + offline banner + sync.
class LaundryProApp extends StatelessWidget {
  const LaundryProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LaundryPro',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const _Gate(),
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = context.read<AuthProvider>();
      final conn = context.read<ConnectivityService>();
      final sync = context.read<SyncEngine>();
      await auth.restore();
      if (!mounted) return;
      await conn.init();
      if (!mounted) return;
      await sync.refreshPending();
      if (!mounted) return;
      if (conn.online) {
        await sync.sync();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && context.read<ConnectivityService>().online) {
      context.read<SyncEngine>().sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.ready) {
      return const Scaffold(body: LoadingState(message: 'Menyiapkan LaundryPro…'));
    }
    if (!auth.loggedIn) {
      return const LoginScreen();
    }
    return const _HomeShell();
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell();

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final sync = context.watch<SyncEngine>();
    final conn = context.watch<ConnectivityService>();
    final courier = auth.isCourier;

    if (auth.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        auth.dismissExpired();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesi berakhir. Silakan masuk lagi.')),
        );
      });
    }

    final tabs = courier
        ? const ['Pickup', 'Lacak', 'Lainnya']
        : const ['Order', 'Pickup', 'Customer', 'Lainnya'];
    final pages = courier
        ? const [PickupsScreen(), TrackScreen(), MoreScreen()]
        : const [OrdersScreen(), PickupsScreen(), CustomersScreen(), MoreScreen()];
    final tabIcons = courier
        ? const [Icons.local_shipping, Icons.search, Icons.menu]
        : const [Icons.receipt_long, Icons.local_shipping, Icons.people, Icons.menu];

    return Scaffold(
      appBar: AppBar(
        title: Text('${auth.name ?? ''} • ${auth.role ?? ''}'),
        actions: [
          if (!conn.online) const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Icon(Icons.cloud_off_outlined),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.sync),
                tooltip: 'Pusat sinkronisasi',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SyncCenterScreen()),
                ),
              ),
              if (sync.pending > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: CircleAvatar(
                    radius: 9,
                    child: Text('${sync.pending}', style: const TextStyle(fontSize: 10)),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (!conn.online) const OfflineBanner(),
          Expanded(child: pages[_tab.clamp(0, pages.length - 1)]),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab.clamp(0, tabs.length - 1),
        onTap: (i) => setState(() => _tab = i),
        type: BottomNavigationBarType.fixed,
        items: [
          for (var i = 0; i < tabs.length; i++)
            BottomNavigationBarItem(
              icon: Icon(tabIcons[i.clamp(0, tabIcons.length - 1)]),
              label: tabs[i],
            ),
        ],
      ),
      floatingActionButton: !courier && _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Order Baru'),
            )
          : null,
    );
  }
}
