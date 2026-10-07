import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:laundrypro/core/network/api_client.dart';
import 'package:laundrypro/core/network/api_exception.dart';
import 'package:laundrypro/core/storage/session_store.dart';

ApiClient _client(Future<http.Response> Function(http.BaseRequest) fn,
        {Future<String?> Function()? token, Future<void> Function()? onUnauthorized}) =>
    ApiClient(httpClient: MockClient(fn), tokenProvider: token, onUnauthorized: onUnauthorized);

void main() {
  group('ApiClient error mapping (kontrak PH13)', () {
    test('422 → ApiException.validation + errors bag', () async {
      final c = _client((_) async => http.Response(
          jsonEncode({'success': false, 'message': 'Validasi gagal.', 'errors': {'email': ['wajib']}, 'code': 'VALIDATION', 'request_id': 'r1'}),
          422));
      try {
        await c.get('/x');
        fail('harus throw');
      } on ApiException catch (e) {
        expect(e.validation, isTrue);
        expect(e.code, 'VALIDATION');
        expect(e.errors, contains('email'));
        expect(e.requestId, isNull); // header tidak ada di fake
      }
    });

    test('401 → ApiException + onUnauthorized dipanggil', () async {
      var called = false;
      final c = _client(
        (_) async => http.Response(jsonEncode({'success': false, 'message': 'Unauth.', 'code': 'UNAUTHENTICATED', 'request_id': 'r2'}), 401),
        onUnauthorized: () async => called = true,
      );
      try {
        await c.get('/x');
        fail('harus throw');
      } on ApiException catch (e) {
        expect(e.unauthorized, isTrue);
      }
      expect(called, isTrue);
    });

    test('429/500 dipetakan', () async {
      final c429 = _client((_) async => http.Response('{}', 429));
      try {
        await c429.get('/x');
        fail('harus throw');
      } on ApiException catch (e) {
        expect(e.rateLimited, isTrue);
      }
      final c500 = _client((_) async => http.Response('oops', 500));
      try {
        await c500.get('/x');
        fail('harus throw');
      } on ApiException catch (e) {
        expect(e.serverError, isTrue);
      }
    });

    test('Authorization header terkirim saat token ada', () async {
      http.BaseRequest? seen;
      final c = _client((r) async {
        seen = r;
        return http.Response('{"success":true,"data":[],"request_id":"r"}', 200);
      }, token: () async => 'tok123');
      await c.get('/orders');
      expect(seen!.headers['Authorization'], 'Bearer tok123');
    });

    test('Idempotency-Key header terkirim untuk POST', () async {
      http.BaseRequest? seen;
      final c = _client((r) async {
        seen = r;
        return http.Response('{"success":true,"data":{},"request_id":"r"}', 201);
      }, token: () async => 't');
      await c.post('/orders', body: {'a': 1}, idempotencyKey: 'k-1');
      expect(seen!.headers['Idempotency-Key'], 'k-1');
    });
  });

  group('SessionStore memory', () {
    test('save/read/clear', () async {
      final s = SessionStore.memory();
      await s.save(token: 't', role: 'owner', name: 'O');
      expect(await s.token(), 't');
      expect(await s.role(), 'owner');
      await s.clear();
      expect(await s.token(), isNull);
    });
  });
}
