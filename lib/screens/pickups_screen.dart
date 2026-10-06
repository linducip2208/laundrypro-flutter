import 'package:flutter/material.dart';

import '../services/api_client.dart';

/// Daftar pickup + update status (kurir; owner juga bisa lihat).
class PickupsScreen extends StatefulWidget {
  const PickupsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<PickupsScreen> createState() => _PickupsScreenState();
}

class _PickupsScreenState extends State<PickupsScreen> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.pickups();
  }

  void _reload() => setState(() => _future = widget.api.pickups());

  Future<void> _mark(int id, String to) async {
    try {
      await widget.api.updatePickupStatus(id, to);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pickup → $to')));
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
        title: const Text('Pickup / Delivery'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final msg = snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat pickup.';
            return Center(child: Text(msg));
          }
          final list = snap.data ?? [];
          if (list.isEmpty) return const Center(child: Text('Tidak ada jadwal pickup.'));
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final p = Map<String, dynamic>.from(list[i] as Map);
              final status = p['status']?.toString() ?? '-';
              return ListTile(
                title: Text('Pickup #${p['id']}'),
                subtitle: Text('Status: $status'),
                trailing: status == 'delivered'
                    ? null
                    : TextButton(
                        onPressed: () => _mark(
                          (p['id'] as num).toInt(),
                          status == 'assigned' ? 'picked_up' : 'delivered',
                        ),
                        child: Text(status == 'assigned' ? 'Jemput' : 'Antar'),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
