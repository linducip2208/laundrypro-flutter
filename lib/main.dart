import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/session_store.dart';
import 'core/sync/sync_engine.dart';
import 'features/auth/presentation/auth_provider.dart';
import 'features/catalog/data/catalog_repository.dart';
import 'features/orders/data/orders_repository.dart';
import 'features/pickups/data/pickups_repository.dart';

void main() {
  final session = SessionStore();
  final api = ApiClient(tokenProvider: session.token);
  final auth = AuthProvider(api, session);
  final sync = SyncEngine(api);
  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<SessionStore>.value(value: session),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<SyncEngine>.value(value: sync),
        ChangeNotifierProvider<ConnectivityService>(
          create: (_) => ConnectivityService(sync),
        ),
        Provider<OrdersRepository>(create: (_) => OrdersRepository(api)),
        Provider<CatalogRepository>(create: (_) => CatalogRepository(api)),
        Provider<PickupsRepository>(create: (_) => PickupsRepository(api)),
      ],
      child: const LaundryProApp(),
    ),
  );
}
