import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_dashboard_screen.dart';

import 'harness.dart';

Future<void> _pump(WidgetTester tester, CatalogServer server) async {
  FlutterSecureStorage.setMockInitialValues({'access_token': 'a'});
  tester.view.physicalSize = const Size(420, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [httpAdapterProvider.overrideWithValue(server)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const PurchaseDashboardScreen(),
      ),
    ),
  );
}

void main() {
  testWidgets('loading, data and alerts', (tester) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..replies['GET /api/purchase/dashboard'] = (_) => gate.future;
    await _pump(tester, server);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete((200, fixture('purchase_dashboard')));
    await tester.pumpAndSettle();
    expect(find.text('Pending Invoices'), findsOneWidget);
    expect(find.text('Approval queue'), findsOneWidget);
    expect(find.text('₹8,844.10'), findsOneWidget);
    expect(find.text('5 draft invoices need attention'), findsOneWidget);
  });

  testWidgets('failed alerts and a failed dashboard both say so', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/purchase/monitoring', {'detail': 'x'}, 500);
    await _pump(tester, server);
    await tester.pumpAndSettle();
    expect(find.text('Pending Invoices'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    server.on('GET /api/purchase/dashboard', {'detail': 'x'}, 403);
    await _pump(tester, server);
    await tester.pumpAndSettle();
    expect(find.text('x'), findsOneWidget);
  });
}
