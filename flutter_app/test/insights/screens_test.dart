import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/ai_assistant/ai_chat.dart';
import 'package:perioxia_crm/features/ai_assistant/presentation/ai_assistant_screen.dart';
import 'package:perioxia_crm/features/insights/csv_share.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_dashboard_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_member_detail_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_clients_list_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_dashboard_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_detail_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_lookup_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_performance_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_points_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_revenue_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_teams_screen.dart';

import 'support.dart';

AdminServer _server() =>
    AdminServer({
        '/api/onboarding/status': own('onboarding'),
        '/api/md/dashboard': admin('md_dashboard'),
        '/api/md/revenue': admin('md_revenue'),
        '/api/md/teams': admin('md_teams'),
        '/api/md/sales': admin('md_sales'),
        '/api/md/monitoring': admin('md_monitoring'),
        '/api/md/points': admin('md_points'),
        '/api/md/employee-lookup': admin('md_employees'),
        '/api/md/employee-lookup/3': admin('md_employee'),
        '/api/md/clients': own('md_clients'),
        '/api/clients': admin('clients'),
        '/api/export/clients': 'ID,Name',
        '/api/manager/dashboard': admin('manager_dashboard'),
        '/api/leads/dashboard': admin('leads_dashboard'),
        '/api/manager/team': admin('manager_team'),
        '/api/manager/monitoring': admin('manager_monitoring'),
        '/api/manager/team/3/performance': admin('manager_member'),
        '/api/teams/mine': admin('teams_mine'),
      })
      ..replies['/api/onboarding/sample-data'] = {'ok': true}
      ..replies['/api/onboarding/dismiss'] = {'dismissed': true};

void main() {
  testWidgets('the setup list sends sample data and dismissal', (tester) async {
    final onboarding = own('onboarding');
    (onboarding['steps'] as List).first['done'] = false;
    final server = _server()..routes['/api/onboarding/status'] = onboarding;
    await pumpScreen(
      tester,
      const ManagerDashboardScreen(),
      server,
      role: AppRole.manager,
    );
    await tapVisible(
      tester,
      find.text('Add sample leads (or import your own)'),
    );
    await scrollTo(tester, find.text('Dismiss'));
    await tapVisible(tester, find.text('Dismiss'));
    expect(writes(server), [
      'POST /api/onboarding/sample-data',
      'POST /api/onboarding/dismiss',
    ]);
  });

  testWidgets('a finished setup list is not shown', (tester) async {
    final server = _server()
      ..routes['/api/onboarding/status'] = {
        ...own('onboarding'),
        'complete': true,
      };
    await pumpScreen(
      tester,
      const MdDashboardScreen(),
      server,
      role: AppRole.md,
    );
    expect(find.text('Dismiss'), findsNothing);
    expect(find.text('Total Revenue'), findsOneWidget);
  });

  testWidgets('a director KPI opens its page', (tester) async {
    await pumpScreen(
      tester,
      const MdDashboardScreen(),
      _server()
        ..routes['/api/onboarding/status'] = {
          ...own('onboarding'),
          'complete': true,
        },
      role: AppRole.md,
    );
    await tapVisible(tester, find.text('Total Revenue'));
    expect(find.text('at /revenue'), findsOneWidget);
  });

  testWidgets('the team overview adds up the workload', (tester) async {
    await pumpScreen(
      tester,
      const TeamScreen(),
      _server(),
      role: AppRole.manager,
    );
    expect(find.text('Active tasks'), findsOneWidget);
    expect(find.text('37'), findsWidgets);
    await scrollTo(tester, find.text('2 overdue'));
    await tester.tap(find.text('Roster'));
    await tester.pumpAndSettle();
    expect(find.text('Top performer'), findsOneWidget);
    expect(find.text('30 leads'), findsOneWidget);
  });

  testWidgets('a risk opens its details', (tester) async {
    await pumpScreen(
      tester,
      const MdRevenueScreen(),
      _server(),
      role: AppRole.md,
    );
    await scrollTo(tester, find.textContaining('INV-0001'));
    await tapVisible(tester, find.textContaining('INV-0001'));
    expect(find.text('Signal Analysis'), findsOneWidget);
    expect(find.text('-20d'), findsOneWidget);
  });

  testWidgets('an alert opens its details and links', (tester) async {
    await pumpScreen(
      tester,
      const MdPerformanceScreen(tab: 'monitoring'),
      _server(),
      role: AppRole.md,
    );
    await scrollTo(tester, find.text('Task SLA Breach'));
    await tapVisible(tester, find.text('Task SLA Breach'));
    await tapVisible(tester, find.widgetWithText(ActionChip, 'Revenue'));
    expect(find.text('at /revenue'), findsOneWidget);
  });

  testWidgets('employee ID finds by the printed code', (tester) async {
    final server = _server()
      ..routes['/api/md/employee-lookup'] = {
        ...admin('md_employees'),
        'total': 2,
      };
    await pumpScreen(
      tester,
      const MdEmployeeLookupScreen(),
      server,
      role: AppRole.md,
    );
    await tester.enterText(find.byType(TextField), 'BGP002');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('QA Manager'), findsOneWidget);
    expect(find.text('QA Admin'), findsNothing);
    expect(server.sent.last.query, isNot(contains('search')));
  });

  testWidgets('the client list is exported', (tester) async {
    final shared = <String>[];
    await pumpScreen(
      tester,
      ProviderScope(
        overrides: [
          csvSharerProvider.overrideWithValue(
            (file, _) async => shared.add(file.name),
          ),
        ],
        child: const MdClientsListScreen(),
      ),
      _server(),
      role: AppRole.md,
    );
    await tester.tap(find.byTooltip('Export CSV'));
    await tester.pumpAndSettle();
    expect(shared, ['clients_export.csv']);
    await tester.tap(find.text('Portfolio'));
    await tester.pumpAndSettle();
    expect(find.text('100.0%'), findsOneWidget);
  });

  testWidgets('the assistant restores its history and shows the data', (
    tester,
  ) async {
    final server = _server()
      ..replies['/api/ai/company-assistant'] = {
        'message': 'Revenue is flat.',
        'executed_actions': [
          {
            'action': 'revenue_summary',
            'params': {'period': 'month'},
            'result': {
              'invoice_count': 2,
              'billed_revenue': 5,
              'paid_revenue': 0,
              'pending_revenue': 5,
              'overdue_revenue': 0,
            },
          },
        ],
      };
    final first = await pumpScreen(
      tester,
      const AiAssistantScreen(),
      server,
      role: AppRole.md,
    );
    expect(find.text('MD AI Assistant'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Revenue?');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Supporting data'));
    expect(find.text('• Month: 2 invoices.'), findsOneWidget);
    expect(find.text('Inputs: period: month'), findsOneWidget);
    expect(server.writes.single.body, containsPair('message', 'Revenue?'));

    final stored = await const FlutterSecureStorage().readAll();
    expect(stored.keys.where((k) => k.startsWith('ai_chat_')), hasLength(1));
    first.invalidate(aiChatProvider);
    await tester.pumpAndSettle();
    expect(find.text('Revenue is flat.'), findsOneWidget);
  });

  for (final (name, screen, role) in <(String, Widget, AppRole)>[
    ('MD dashboard', const MdDashboardScreen(), AppRole.md),
    ('MD revenue', const MdRevenueScreen(), AppRole.md),
    ('MD teams', const MdTeamsScreen(), AppRole.md),
    ('MD sales', const MdPerformanceScreen(), AppRole.md),
    ('MD monitoring', const MdPerformanceScreen(tab: 'monitoring'), AppRole.md),
    ('employee', const MdEmployeeDetailScreen(userId: 3), AppRole.md),
    ('points', const MdPointsScreen(), AppRole.md),
    ('manager dashboard', const ManagerDashboardScreen(), AppRole.manager),
    ('team', const TeamScreen(), AppRole.manager),
    ('team member', const TeamMemberDetailScreen(userId: 3), AppRole.manager),
  ]) {
    testWidgets('$name fits a small phone in Hindi, dark', (tester) async {
      await pumpScreen(
        tester,
        screen,
        _server(),
        role: role,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
      );
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
