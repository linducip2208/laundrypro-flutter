import 'package:flutter/material.dart';

import '../services/api_client.dart';

/// Lacak order tanpa login (publik): nomor order + no HP.
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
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
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.api.track(orderNo: _orderNo.text.trim(), phone: _phone.text.trim());
      setState(() => _result = res);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _result?['order'] as Map? ?? _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Lacak Cucian')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: _orderNo,
              decoration: const InputDecoration(labelText: 'Nomor order (cth INV-...)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'No HP', border: OutlineInputBorder()),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Lacak')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            if (order != null) ...[
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  title: Text(order['order_no']?.toString() ?? '-'),
                  subtitle: Text('Status: ${order['status'] ?? '-'}'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
