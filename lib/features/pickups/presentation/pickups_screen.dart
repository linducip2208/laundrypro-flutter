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

  Future<void> _uploadProof(int id) async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
    if (img == null) return;
    try {
      await context.read<ApiClient>().uploadProof(id, await img.readAsBytes(), img.name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti terkirim.')));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Offline — foto bukti butuh koneksi.')));
      }
    }
  }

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
            separatorBuilder: (_, __) => const Divider(height: 1),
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
                onTap: next == null
                    ? null
                    : () => showModalBottomSheet(
                          context: context,
                          builder: (c) => SafeArea(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ListTile(
                                  leading: const Icon(Icons.camera_alt_outlined),
                                  title: const Text('Foto bukti serah-terima'),
                                  onTap: () {
                                    Navigator.pop(c);
                                    _uploadProof(id);
                                  },
                                ),
                                ListTile(
                                  leading: const Icon(Icons.arrow_forward),
                                  title: Text('Lanjut ke $next'),
                                  onTap: () {
                                    Navigator.pop(c);
                                    _status(id, status);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
              );
            },
          );
        },
      ),
    );
  }

  String _label(String next) => switch (next) {
        'assigned' => ' tugaskan',
        'enroute' => 'Berangkat',
        'arrived' => 'Sampai',
        'completed' => 'Selesai',
        _ => next,
      };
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
