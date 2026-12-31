import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/sales_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_trash_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/unassigned_pool_screen.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';

import '../net/fake_server.dart';
import '../ui/fixtures.dart';
import 'fixtures.dart';
import 'harness.dart';

Future<void> _switchTeam(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await const FlutterSecureStorage().write(key: 'active_team_id', value: '2');
  container.read(dataScopeProvider.notifier).reset();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switching team drops the old team\'s leads', (tester) async {
    final server = salesServer();
    final container = await pumpScreen(
      tester,
      server,
      const LeadsListScreen(),
      role: AppRole.manager,
    );
    expect(find.text('Arjun Logistics 45'), findsOneWidget);

    server.get('/api/leads', {'items': <Object>[], 'total': 0});
    await _switchTeam(tester, container);

    expect(server.to('/api/leads').last.team, '2');
    expect(find.text('Arjun Logistics 45'), findsNothing);
    expect(find.text('No leads found in this view.'), findsOneWidget);
  });

  testWidgets('a lead the new team may not see is taken off the screen', (
    tester,
  ) async {
    final server = salesServer();
    final container = await pumpScreen(
      tester,
      server,
      const LeadDetailScreen(leadId: 2),
      role: AppRole.manager,
    );
    expect(find.text('Diya Clinic 2'), findsWidgets);

    server.get('/api/leads/2', {
      'detail': 'You do not have access to this lead',
    }, 403);
    await _switchTeam(tester, container);

    expect(find.text('Diya Clinic 2'), findsNothing);
    expect(find.text('You do not have access to this lead'), findsOneWidget);
  });

  testWidgets('a list under another page reloads after a change made there', (
    tester,
  ) async {
    final server = salesServer();
    final container = await pumpScreen(tester, server, const LeadsListScreen());
    final list = tester.element(find.byType(LeadsListScreen));
    GoRouter.of(list).push('/leads/2');
    await tester.pumpAndSettle();
    final loads = server.queries('/api/leads').length;

    server.get('/api/leads', {'items': <Object>[], 'total': 0});
    container.read(leadsRevisionProvider.notifier).bump();
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.text('page /leads/2'))).pop();
    await tester.pumpAndSettle();

    expect(server.queries('/api/leads').length, greaterThan(loads));
    expect(find.text('Arjun Logistics 45'), findsNothing);
  });

  testWidgets('a refused assignment reloads the lead', (tester) async {
    final server = salesServer()
      ..get('/api/leads/2', {
        ...fixture('lead_detail'),
        'assigned_to_id': null,
      });
    server.routes['PUT /api/leads/2'] = (_) =>
        (409, {'detail': 'This lead was already assigned to someone else'});
    await pumpScreen(
      tester,
      server,
      const LeadDetailScreen(leadId: 2),
      role: AppRole.manager,
    );
    final loads = server.queries('/api/leads/2').length;

    await tester.tap(find.widgetWithText(OutlinedButton, 'Assign'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Sales').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Assign'));
    await tester.pumpAndSettle();

    expect(
      find.text('This lead was already assigned to someone else'),
      findsOneWidget,
    );
    expect(server.queries('/api/leads/2').length, greaterThan(loads));
  });

  for (final (path, screen) in [
    ('/leads', LeadsListScreen),
    ('/leads/unassigned', UnassignedPoolScreen),
    ('/leads/trash', LeadTrashScreen),
    ('/leads/2', LeadDetailScreen),
  ]) {
    testWidgets('$path opens its own screen', (tester) async {
      storeTokens();
      final server = salesServer()..get('/api/leads/2', fixture('lead_detail'));
      final router = GoRouter(initialLocation: path, routes: salesRoutes);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            httpAdapterProvider.overrideWithValue(server),
            authProvider.overrideWith(() => FixedAuth(signedIn(AppRole.md))),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
