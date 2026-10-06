import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:laundrypro/app.dart';
import 'package:laundrypro/providers/auth_provider.dart';
import 'package:laundrypro/services/api_client.dart';
import 'package:laundrypro/services/session_store.dart';

void main() {
  testWidgets('App boots ke layar login', (WidgetTester tester) async {
    final session = SessionStore.memory();
    final api = ApiClient(session);
    await tester.pumpWidget(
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
    // Jangan pumpAndSettle: CircularProgressIndicator animasi terus.
    // Tunggu restore() sesi async selesai (secure storage = method channel).
    for (var i = 0; i < 20 && find.text('LaundryPro — Masuk').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('LaundryPro — Masuk'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
