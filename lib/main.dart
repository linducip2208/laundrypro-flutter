import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'services/api_client.dart';
import 'services/session_store.dart';

void main() {
  final session = SessionStore();
  final api = ApiClient(session);
  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(api, session),
        ),
      ],
      child: const LaundryProApp(),
    ),
  );
}
