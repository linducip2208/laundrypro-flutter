import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:laundrypro/core/network/api_client.dart';
import 'package:laundrypro/core/storage/session_store.dart';
import 'package:laundrypro/features/catalog/data/catalog_repository.dart';

ApiClient _client(Future<http.Response> Function(http.BaseRequest) fn) =>
    ApiClient(httpClient: MockClient(fn), tokenProvider: SessionStore.memory().token);

void main() {
  group('Tenant API completeness v3 (contract)', () {
    test('GET /customers/{id} detail envelope', () async {
      final c = _client((r) async {
        expect(r.url.path.endsWith('/customers/7'), isTrue);
        return http.Response(jsonEncode({'data': {'id': 7, 'name': 'Budi'}}), 200);
      });
      final repo = CatalogRepository(c);
      final d = await repo.customerDetail(7);
      expect(d['name'], 'Budi');
    });

    test('PATCH /customers/{id} update', () async {
      String? method;
      final c = _client((r) async {
        method = r.method;
        return http.Response(jsonEncode({'data': {'id': 7, 'name': 'X'}}), 200);
      });
      final repo = CatalogRepository(c);
      await repo.updateCustomer(7, {'name': 'X'});
      expect(method, 'PATCH');
    });

    test('GET /customers/{id}/loyalty', () async {
      final c = _client((_) async => http.Response(
          jsonEncode({'data': {'customer_id': 7, 'loyalty_points': 10, 'history': []}}), 200));
      final repo = CatalogRepository(c);
      final d = await repo.loyalty(7);
      expect(d['loyalty_points'], 10);
    });

    test('GET /vouchers list', () async {
      final c = _client((_) async => http.Response(jsonEncode({'data': [
            {'code': 'HEMAT10'}
          ]}), 200));
      final repo = CatalogRepository(c);
      final v = await repo.vouchers();
      expect(v.first['code'], 'HEMAT10');
    });

    test('GET /shifts/active 404 → null', () async {
      final c = _client((_) async => http.Response('{"message":"x"}', 404));
      final repo = CatalogRepository(c);
      expect(await repo.activeShift(), isNull);
    });

    test('GET /orders/{id}/receipt', () async {
      final c = _client((_) async => http.Response(
          jsonEncode({'data': {'order_no': 'INV-1', 'total_idr': 50000}}), 200));
      final repo = CatalogRepository(c);
      final r = await repo.receipt(1);
      expect(r['order_no'], 'INV-1');
    });
  });
}
