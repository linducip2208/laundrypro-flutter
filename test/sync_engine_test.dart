import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:laundrypro/core/network/api_client.dart';
import 'package:laundrypro/core/storage/local_db.dart';
import 'package:laundrypro/core/sync/sync_engine.dart';
import 'package:laundrypro/features/pickups/data/pickups_repository.dart';

/// Sync engine v4: reclaim syncing + pengiriman remarks pickup.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDb.testDbPath = p.join(Directory.systemTemp.path, 'lp_sync_${DateTime.now().millisecondsSinceEpoch}.db');
  });

  tearDownAll(() async {
    await LocalDb.instance.close();
  });

  test('reclaimSyncing kembalikan item syncing ke pending', () async {
    final api = ApiClient(
      httpClient: MockClient((_) async => throw const SocketException('offline')),
      tokenProvider: () async => null,
    );
    final repo = PickupsRepository(api);
    await repo.updateStatus(99, 'enroute');
    var pending = await LocalDb.instance.pending(limit: 50);
    expect(pending.any((e) => e['op'] == 'pickup.status'), isTrue);

    final db = await LocalDb.instance.db;
    await db.update('outbox', {'status': 'syncing'}, where: "op = 'pickup.status'");
    expect(await LocalDb.instance.pendingCount(), 0);

    final engine = SyncEngine(api);
    await engine.sync(); // reclaim + backoff: item kembali pending
    expect(await LocalDb.instance.pendingCount(), greaterThanOrEqualTo(1));

    // Bersihkan agar tidak mengganggu test lain.
    for (final item in await LocalDb.instance.pending(limit: 50)) {
      await LocalDb.instance.markSynced(item['id'] as int);
    }
  });

  test('pickup offline sertakan remarks di payload outbox', () async {
    final api = ApiClient(
      httpClient: MockClient((_) async => throw const SocketException('offline')),
      tokenProvider: () async => null,
    );
    final repo = PickupsRepository(api);
    await repo.updateStatus(100, 'failed', remarks: 'Alamat kosong');
    final pending = await LocalDb.instance.pending(limit: 50);
    final item = pending.firstWhere((e) => e['entity_local_id'] == '100');
    final payload = jsonDecode(item['payload'] as String) as Map<String, dynamic>;
    expect(payload['remarks'], 'Alamat kosong');

    for (final e in pending) {
      await LocalDb.instance.markSynced(e['id'] as int);
    }
  });

  test('reclaimSyncing langsung mengembalikan status syncing', () async {
    final db = await LocalDb.instance.db;
    await db.delete('outbox');
    final api = ApiClient(
      httpClient: MockClient((_) async => throw const SocketException('offline')),
      tokenProvider: () async => null,
    );
    final repo = PickupsRepository(api);
    await repo.updateStatus(101, 'arrived');
    expect(await LocalDb.instance.pendingCount(), 1);
    await LocalDb.instance.reclaimSyncing();
    expect(await LocalDb.instance.pendingCount(), 1);
    for (final item in await LocalDb.instance.pending(limit: 50)) {
      await LocalDb.instance.markSynced(item['id'] as int);
    }
  });

  test('getBytes kirim Authorization + X-Request-ID', () async {
    String? auth;
    String? reqId;
    final api = ApiClient(
      httpClient: MockClient((r) async {
        auth = r.headers['Authorization'];
        reqId = r.headers['X-Request-ID'];
        return http.Response.bytes([1, 2, 3], 200);
      }),
      tokenProvider: () async => 'tok',
    );
    final bytes = await api.getBytes('/pickups/1/proof');
    expect(bytes, [1, 2, 3]);
    expect(auth, 'Bearer tok');
    expect(reqId, isNotNull);
  });
}
