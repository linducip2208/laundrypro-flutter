import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import 'screens/login_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/pickups_screen.dart';
import 'screens/tracking_screen.dart';

/// Entry: restore sesi, arahkan ke login atau home sesuai role.
class LaundryProApp extends StatelessWidget {
  const LaundryProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LaundryPro',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const _Gate(),
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<AuthProvider>().restore());
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final api = context.read<ApiClient>();
    if (!auth.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.loggedIn) {
      return Scaffold(
        body: Column(
          children: [
            Expanded(child: LoginScreen(onLoggedIn: auth.login)),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => TrackingScreen(api: api)),
                ),
                child: const Text('Lacak cucian tanpa login →'),
              ),
            ),
          ],
        ),
      );
    }
    return _HomeShell(api: api);
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.api});

  final ApiClient api;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final courier = auth.isCourier;
    final tabs = courier
        ? const ['Pickup', 'Lacak']
        : const ['Order', 'Pickup', 'Lacak'];
    final pages = courier
        ? [PickupsScreen(api: widget.api), TrackingScreen(api: widget.api)]
        : [OrdersScreen(api: widget.api), PickupsScreen(api: widget.api), TrackingScreen(api: widget.api)];

    return Scaffold(
      appBar: AppBar(
        title: Text('LaundryPro • ${auth.name ?? ''} (${auth.role ?? ''})'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
            onPressed: () => auth.logout(),
          ),
        ],
      ),
      body: pages[_tab.clamp(0, pages.length - 1)],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab.clamp(0, tabs.length - 1),
        onTap: (i) => setState(() => _tab = i),
        items: [for (final t in tabs) BottomNavigationBarItem(icon: const Icon(Icons.local_laundry_service), label: t)],
      ),
    );
  }
}
