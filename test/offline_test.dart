import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:laundrypro/core/network/api_client.dart';
import 'package:laundrypro/core/storage/local_db.dart';
import 'package:laundrypro/core/storage/session_store.dart';
import 'package:laundrypro/features/auth/presentation/auth_provider.dart';
import 'package:laundrypro/features/orders/data/orders_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDb.testDbPath = p.join(Directory.systemTemp.path, 'lp_test_${DateTime.now().millisecondsSinceEpoch}.db');
  });

  tearDownAll(() async {
    await LocalDb.instance.close();
  });

  group('AuthProvider', () {
    test('login sukses simpan sesi + role dari /auth/me', () async {
      final session = SessionStore.memory();
      final api = ApiClient(
        httpClient: MockClient((r) async {
          if (r.url.path.endsWith('/auth/login')) {
            return http.Response(jsonEncode({'token': 'tok', 'user': {'email': 'o@x.id'}}), 200);
          }
          return http.Response(
              jsonEncode({'user': {'id': 1, 'name': 'Owner', 'email': 'o@x.id'}, 'role': 'owner'}), 200);
        }),
        tokenProvider: session.token,
      );
      final auth = AuthProvider(api, session);
      await auth.login('o@x.id', 'password');
      expect(auth.loggedIn, isTrue);
      expect(auth.role, 'owner');
      expect(await session.token(), 'tok');
    });

    test('restore tanpa token → tidak login', () async {
      final session = SessionStore.memory();
      final api = ApiClient(httpClient: MockClient((_) async => http.Response('{}', 401)), tokenProvider: session.token);
      final auth = AuthProvider(api, session);
      await auth.restore();
      expect(auth.ready, isTrue);
      expect(auth.loggedIn, isFalse);
    });

    test('handleUnauthorized → sesi dibersihkan + expired', () async {
      final session = SessionStore.memory();
      await session.save(token: 't', role: 'owner', name: 'O');
      final api = ApiClient(httpClient: MockClient((_) async => http.Response('{}', 200)), tokenProvider: session.token);
      final auth = AuthProvider(api, session);
      await auth.restore();
      expect(auth.loggedIn, isTrue);
      await auth.handleUnauthorized();
      expect(auth.loggedIn, isFalse);
      expect(auth.sessionExpired, isTrue);
      expect(await session.token(), isNull);
    });
  });

  group('OrdersRepository offline', () {
    test('create offline → temp + outbox', () async {
      final session = SessionStore.memory();
      final api = ApiClient(
        httpClient: MockClient((_) async => throw const SocketException('offline')),
        tokenProvider: session.token,
      );
      final repo = OrdersRepository(api);
      final order = await repo.create({
        'outlet_id': 1,
        'customer_phone': '+6281',
        'items': [
          {'service_id': 1, 'qty': 1, 'unit': 'kg', 'unit_price_idr': 10000}
        ],
      });
      expect(order['pendingSync'], isTrue);
      expect((order['order_no'] as String).startsWith('OFFLINE-'), isTrue);
      expect(await LocalDb.instance.pendingCount(), greaterThanOrEqualTo(1));
    });

    test('list offline → dari cache', () async {
      final session = SessionStore.memory();
      final api = ApiClient(
        httpClient: MockClient((_) async => throw const SocketException('offline')),
        tokenProvider: session.token,
      );
      final repo = OrdersRepository(api);
      final list = await repo.list();
      expect(list, isNotEmpty); // dari order temp test sebelumnya
    });
  });
}
