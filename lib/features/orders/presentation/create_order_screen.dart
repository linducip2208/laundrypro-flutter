import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_states.dart';
import '../../catalog/data/catalog_repository.dart';
import '../data/orders_repository.dart';

/// POS kasir (PH21): katalog cache offline, voucher check, total real-time,
/// simpan offline → antre sync. Harga final dari server (source of truth).
class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({super.key});

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _Item {
  _Item(this.service, this.qty);

  final Map<String, dynamic> service;
  int qty;
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _voucher = TextEditingController();
  final _serviceSearch = TextEditingController();
  String _serviceQuery = '';
  int? _outletId;
  final List<_Item> _items = [];
  int _voucherDiscount = 0;
  String? _voucherError;
  bool _saving = false;
  bool _loadingCatalog = true;
  String? _catalogError;
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _outlets = [];

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    _voucher.dispose();
    _serviceSearch.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    try {
      final catalog = context.read<CatalogRepository>();
      final s = await catalog.services();
      final o = await catalog.outlets();
      if (!mounted) return;
      setState(() {
        _services = s;
        _outlets = o;
        if (o.length == 1) {
          _outletId = (o.first['id'] as num).toInt();
        }
        _loadingCatalog = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _catalogError = e.message;
          _loadingCatalog = false;
        });
      }
    } on NetworkException {
      if (mounted) {
        // Catalog cache sudah diisi repository (offline).
        setState(() => _loadingCatalog = false);
      }
    }
  }

  List<Map<String, dynamic>> get _filteredServices {
    if (_serviceQuery.isEmpty) return _services;
    final q = _serviceQuery.toLowerCase();
    return _services.where((s) => '${s['name'] ?? ''}'.toLowerCase().contains(q)).toList();
  }

  int get _subtotal {
    var t = 0;
    for (final it in _items) {
      final price = _priceOf(it.service);
      t += it.qty * price;
    }
    return t;
  }

  int _priceOf(Map<String, dynamic> s) {
    // price_idr / default_price_idr dari cache; server tetap final.
    final p = s['price_idr'] ?? s['default_price_idr'] ?? 0;
    return (p as num).toInt();
  }

  Future<void> _checkVoucher() async {
    final code = _voucher.text.trim();
    if (code.isEmpty) {
      setState(() {
        _voucherDiscount = 0;
        _voucherError = null;
      });
      return;
    }
    try {
      final res = await context.read<CatalogRepository>().checkVoucher(code, _subtotal);
      setState(() {
        _voucherDiscount = (res['discount_idr'] as num?)?.toInt() ?? 0;
        _voucherError = null;
      });
    } on ApiException catch (e) {
      setState(() {
        _voucherDiscount = 0;
        _voucherError = e.message;
      });
    } on NetworkException {
      setState(() => _voucherError = 'Offline — voucher dicek saat sync.');
    }
  }

  Future<void> _save() async {
    if (_outletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih outlet dulu.')));
      return;
    }
    if (_phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi no. HP customer.')));
      return;
    }
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tambah minimal 1 item.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final order = await context.read<OrdersRepository>().create({
        'outlet_id': _outletId,
        'customer_phone': _phone.text.trim(),
        if (_name.text.trim().isNotEmpty) 'customer_name': _name.text.trim(),
        'items': [
          for (final it in _items)
            {
              'service_id': it.service['id'],
              'qty': it.qty,
              'unit': it.service['unit'] ?? 'kg',
              'unit_price_idr': _priceOf(it.service),
            }
        ],
        if (_voucher.text.trim().isNotEmpty) 'voucher_code': _voucher.text.trim(),
      });
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(order['pendingSync'] == true
            ? 'Offline — order antre sync (${order['order_no']}).'
            : 'Order ${order['order_no'] ?? ''} dibuat. Total ${idr(order['total_idr'])}'),
      ));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Offline — order antre sync.')));
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingCatalog) {
      return Scaffold(appBar: AppBar(title: const Text('Order baru')), body: const LoadingState());
    }
    if (_catalogError != null && _services.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order baru')),
        body: ErrorState(message: _catalogError!, onRetry: () async {
          setState(() => _loadingCatalog = true);
          await _loadCatalog();
        }),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Order baru (POS)')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          DropdownButtonFormField<int>(
            initialValue: _outletId,
            items: [for (final o in _outlets) DropdownMenuItem(value: (o['id'] as num).toInt(), child: Text('${o['name']}'))],
            onChanged: (v) => setState(() {
              _outletId = v;
            }),
            decoration: const InputDecoration(labelText: 'Outlet', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'No. HP customer*', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nama customer', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          Text('Item', style: Theme.of(context).textTheme.titleSmall),
          for (var i = 0; i < _items.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${_items[i].service['name']} • ${idr(_priceOf(_items[i].service))}'),
              subtitle: Text('Qty: ${_items[i].qty}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove),
                    onPressed: () => setState(() {
                      _items[i].qty = (_items[i].qty - 1).clamp(1, 999);
                    }),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => setState(() => _items[i].qty = (_items[i].qty + 1).clamp(1, 999)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _items.removeAt(i)),
                  ),
                ],
              ),
            ),
          TextField(
            controller: _serviceSearch,
            decoration: const InputDecoration(
              labelText: 'Cari layanan…',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _serviceQuery = v.trim()),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final s in _filteredServices)
                ActionChip(
                  label: Text('${s['name']}'),
                  onPressed: () => setState(() {
                    final ix = _items.indexWhere((e) => e.service['id'] == s['id']);
                    if (ix >= 0) {
                      _items[ix].qty = (_items[ix].qty + 1).clamp(1, 999);
                    } else {
                      _items.add(_Item(s, 1));
                    }
                  }),
                ),
              if (_filteredServices.isEmpty) const Text('Tidak ada layanan cocok.'),
            ],
          ),
          if (_services.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Menampilkan ${_filteredServices.length} dari ${_services.length} layanan.',
                  style: const TextStyle(fontSize: 11)),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _voucher,
                  decoration: const InputDecoration(labelText: 'Kode voucher', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(onPressed: _checkVoucher, child: const Text('Cek')),
            ],
          ),
          if (_voucherError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_voucherError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Subtotal'), Text(idr(_subtotal))]),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Voucher'), Text('-${idr(_voucherDiscount)}')]),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Estimasi total', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(idr(_subtotal - _voucherDiscount), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Text('Harga & pajak final dihitung server.', style: TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Simpan order'),
            ),
          ),
        ],
      ),
    );
  }
}
