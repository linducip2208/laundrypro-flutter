import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:laundrypro/app.dart';
import 'package:laundrypro/core/network/api_client.dart';
import 'package:laundrypro/core/storage/session_store.dart';
import 'package:laundrypro/core/sync/sync_engine.dart';
import 'package:laundrypro/features/auth/presentation/auth_provider.dart';
import 'package:laundrypro/features/catalog/data/catalog_repository.dart';
import 'package:laundrypro/features/orders/data/orders_repository.dart';
import 'package:laundrypro/features/pickups/data/pickups_repository.dart';

Widget _harness() {
  final session = SessionStore.memory();
  final api = ApiClient(tokenProvider: session.token);
  final auth = AuthProvider(api, session);
  final sync = SyncEngine(api);
  return MultiProvider(
    providers: [
      Provider<ApiClient>.value(value: api),
      Provider<SessionStore>.value(value: session),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<SyncEngine>.value(value: sync),
      ChangeNotifierProvider<ConnectivityService>.value(value: ConnectivityService(sync)),
      Provider<OrdersRepository>(create: (_) => OrdersRepository(api)),
      Provider<CatalogRepository>(create: (_) => CatalogRepository(api)),
      Provider<PickupsRepository>(create: (_) => PickupsRepository(api)),
    ],
    child: const LaundryProApp(),
  );
}

void main() {
  testWidgets('App boots ke layar login', (WidgetTester tester) async {
    await tester.pumpWidget(_harness());
    // Tunggu restore() sesi async selesai (tanpa pumpAndSettle: spinner animasi terus).
    for (var i = 0; i < 20 && find.text('LaundryPro — Masuk').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('LaundryPro — Masuk'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
