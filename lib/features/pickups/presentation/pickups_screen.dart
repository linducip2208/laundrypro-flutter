import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../data/pickups_repository.dart';

/// Daftar pickup kurir + update status + upload bukti (PH28).
class PickupsScreen extends StatefulWidget {
  const PickupsScreen({super.key});

  @override
  State<PickupsScreen> createState() => _PickupsScreenState();
}

class _PickupsScreenState extends State<PickupsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<PickupsRepository>().list();

  void _reload() => setState(() => _future = _load());

  Future<void> _status(int id, String cur) async {
    final next = _next(cur);
    if (next == null) return;
    try {
      await context.read<PickupsRepository>().updateStatus(id, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pickup → $next')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Offline — status antre sync.')));
        _reload();
      }
    }
  }

  String? _next(String cur) => switch (cur) {
        'scheduled' => 'assigned',
        'assigned' => 'enroute',
        'enroute' => 'arrived',
        'arrived' => 'completed',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final offline = !context.watch<ConnectivityService>().online;
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingState(message: 'Memuat pickup…');
          }
          if (snap.hasError) {
            final e = snap.error;
            return ErrorState(
              message: e is ApiException ? e.message : 'Gagal memuat pickup.',
              offline: e is NetworkException || offline,
              onRetry: () async => _reload(),
            );
          }
          final list = snap.data ?? [];
          if (list.isEmpty) return const EmptyState(message: 'Tidak ada jadwal pickup.');
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final p = list[i];
              final id = (p['id'] as num).toInt();
              final status = '${p['status'] ?? '-'}';
              final next = _next(status);
              return ListTile(
                title: Text('Pickup #$id • ${p['kind'] ?? ''}'),
                subtitle: Text('${p['address'] ?? ''}\n${p['scheduled_date'] ?? ''} ${p['slot'] ?? ''}'),
                isThreeLine: true,
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusBadge(status: status),
                    if (next != null)
                      TextButton(onPressed: () => _status(id, status), child: Text(_label(next))),
                  ],
                ),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => PickupDetailScreen(pickupId: id),
                  ));
                  _reload();
                },
              );
            },
          );
        },
      ),
    );
  }

  String _label(String next) => switch (next) {
        'assigned' => 'Tugaskan',
        'enroute' => 'Berangkat',
        'arrived' => 'Sampai',
        'completed' => 'Selesai',
        'failed' => 'Gagal',
        'cancelled' => 'Batal',
        _ => next,
      };
}

/// Detail pickup: timeline, GPS, bukti, aksi status failed/cancelled.
class PickupDetailScreen extends StatefulWidget {
  const PickupDetailScreen({super.key, required this.pickupId});
  final int pickupId;
  @override
  State<PickupDetailScreen> createState() => _PickupDetailScreenState();
}

class _PickupDetailScreenState extends State<PickupDetailScreen> {
  late Future<Map<String, dynamic>> _future;
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final res = await context.read<ApiClient>().get('/pickups/${widget.pickupId}');
    return Map<String, dynamic>.from((res as Map)['data'] as Map);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _update(String to, {String? remarks}) async {
    try {
      await context.read<PickupsRepository>().updateStatus(widget.pickupId, to, remarks: remarks);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pickup → $to')));
        _reload();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Offline — status antre sync.')));
        _reload();
      }
    }
  }

  Future<void> _failDialog() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tandai gagal'),
        content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Alasan gagal', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) _update('failed', remarks: c.text.trim().isEmpty ? null : c.text.trim());
  }

  Future<void> _viewProof() async {
    final repo = context.read<PickupsRepository>();
    try {
      final bytes = await repo.proofBytes(widget.pickupId);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Bukti #${widget.pickupId}'),
          content: Image.memory(Uint8List.fromList(bytes), errorBuilder: (_, _, _) => const Text('Format bukti tidak didukung.')),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Offline — lihat bukti butuh koneksi.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Pickup #${widget.pickupId}')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const LoadingState(message: 'Memuat pickup…');
            if (snap.hasError) {
              return ErrorState(
                message: snap.error is ApiException ? (snap.error as ApiException).message : 'Gagal memuat.',
                offline: snap.error is NetworkException,
                onRetry: () async => _reload(),
              );
            }
            final p = snap.data!;
            final events = (p['events'] as List?) ?? [];
            final status = '${p['status'] ?? '-'}';
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    title: Text('Pickup #${p['id']} • ${p['kind'] ?? ''}'),
                    subtitle: Text('${p['address'] ?? ''}\n${p['scheduled_date'] ?? ''} ${p['slot'] ?? ''}\nGPS: ${p['lat'] ?? '-'}, ${p['lng'] ?? '-'}'),
                    trailing: StatusBadge(status: status),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Timeline (${events.length})', style: Theme.of(context).textTheme.titleSmall),
                for (final e in events)
                  ListTile(
                    dense: true,
                    title: Text('${(e as Map)['event'] ?? ''}'),
                    subtitle: Text('${(e)['created_at'] ?? ''}'),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final api = context.read<ApiClient>();
                        final img = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
                        if (img == null) return;
                        if (!context.mounted) return;
                        try {
                          await api.uploadProof(widget.pickupId, await img.readAsBytes(), img.name);
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti terkirim.')));
                        } on ApiException catch (e) {
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                        } on NetworkException {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Offline — bukti butuh koneksi, coba lagi saat online.')));
                          }
                        }
                      },
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Bukti'),
                    ),
                    OutlinedButton.icon(onPressed: _failDialog, icon: const Icon(Icons.error_outline), label: const Text('Gagal')),
                    OutlinedButton.icon(onPressed: () => _update('cancelled'), icon: const Icon(Icons.cancel_outlined), label: const Text('Batal')),
                    OutlinedButton.icon(onPressed: _viewProof, icon: const Icon(Icons.image_outlined), label: const Text('Lihat Bukti')),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Lacak cucian publik (tanpa login).
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _orderNo = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void dispose() {
    _orderNo.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_orderNo.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Isi nomor order dan no. HP.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await context.read<ApiClient>().track(
            orderNo: _orderNo.text.trim(),
            phone: _phone.text.trim(),
          );
      setState(() => _result = res);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } on NetworkException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _result?['order'] is Map
        ? Map<String, dynamic>.from(_result!['order'] as Map)
        : _result;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _orderNo,
          decoration: const InputDecoration(labelText: 'Nomor order (cth INV-…)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'No. HP', border: OutlineInputBorder()),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Lacak')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (order != null) ...[
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: Text('${order['order_no'] ?? '-'}'),
              subtitle: Text('Total ${idr((order['total_idr'] as num?) ?? 0)}'),
              trailing: StatusBadge(status: '${order['status'] ?? '-'}'),
            ),
          ),
        ],
      ],
    );
  }
}
