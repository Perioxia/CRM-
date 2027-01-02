import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/clients/presentation/client_detail_screen.dart';
import 'package:perioxia_crm/features/clients/presentation/clients_list_screen.dart';
import 'package:perioxia_crm/features/dashboard/presentation/dashboard_screen.dart';
import 'package:perioxia_crm/features/dashboard/presentation/sales_reports_screen.dart';
import 'package:perioxia_crm/features/follow_ups/presentation/follow_ups_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_trash_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/unassigned_pool_screen.dart';
import 'package:perioxia_crm/features/performance/presentation/performance_screen.dart';
import 'package:perioxia_crm/features/tasks/presentation/tasks_screen.dart';
import 'package:perioxia_crm/shared/sheets/create_lead_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';

import 'harness.dart';

void main() {
  testWidgets('dashboard shows the figures', (tester) async {
    await pumpScreen(tester, salesServer(), const DashboardScreen());
    expect(find.text('30'), findsWidgets);
    await showInPage(tester, find.text('Send proposal 1'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard: a response without metrics is an error, not zeros', (
    tester,
  ) async {
    final server = salesServer()..get('/api/leads/dashboard', {'ok': true});
    await pumpScreen(tester, server, const DashboardScreen());
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Total Leads'), findsNothing);
  });

  testWidgets('performance shows the figures', (tester) async {
    await pumpScreen(tester, salesServer(), const PerformanceScreen());
    expect(find.text('₹26,532.30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reports ask for the chosen period', (tester) async {
    final server = salesServer();
    await pumpScreen(tester, server, const SalesReportsScreen());
    expect(server.queries('/api/leads/dashboard').single, isEmpty);
    await tester.tap(find.text('7 Days'));
    await tester.pumpAndSettle();
    expect(server.queries('/api/leads/dashboard').last, {'period': 'week'});
    await showInPage(tester, find.text('Sources'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new lead from a manager carries the chosen owner', (
    tester,
  ) async {
    final server = salesServer();
    server.routes['POST /api/leads'] = (_) =>
        (201, {'id': 80, 'assigned_to_id': 3});
    await pumpScreen(
      tester,
      server,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSheet(context, const CreateLeadSheet()),
            child: const Text('open'),
          ),
        ),
      ),
      role: AppRole.manager,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'Meera');
    await tapInPage(tester, find.byType(DropdownButtonFormField<int?>));
    await tester.tap(find.text('QA Sales').last);
    await tester.pumpAndSettle();
    await tapInPage(tester, find.text('Create Lead'));

    expect(server.queries('/api/leads/team-members').single, {'team_id': '1'});
    expect(server.sent(server.writes.single), {
      'name': 'Meera',
      'team_id': 1,
      'assigned_to_id': 3,
    });
  });

  final screens = <String, Widget>{
    'leads': const LeadsListScreen(),
    'pool': const UnassignedPoolScreen(),
    'trash': const LeadTrashScreen(),
    'lead': const LeadDetailScreen(leadId: 2),
    'clients': const ClientsListScreen(),
    'client': const ClientDetailScreen(clientId: 1),
    'tasks': const TasksScreen(),
    'follow-ups': const FollowUpsScreen(),
    'dashboard': const DashboardScreen(),
    'performance': const PerformanceScreen(),
    'reports': const SalesReportsScreen(),
    'new lead': const Scaffold(body: CreateLeadSheet()),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key} fits a small phone in Hindi, dark', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        salesServer(),
        entry.value,
        role: AppRole.md,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
      );
      final page = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      if (page.evaluate().isNotEmpty) {
        for (var i = 0; i < 15; i++) {
          await tester.drag(page.first, const Offset(0, -400));
          await tester.pumpAndSettle();
        }
      }
      expect(tester.takeException(), isNull);
      expect(translate('hi', 'Leads'), isNot('Leads'));
    });
  }
}
