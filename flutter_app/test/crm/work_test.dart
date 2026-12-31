import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/clients/presentation/clients_list_screen.dart';
import 'package:perioxia_crm/features/follow_ups/presentation/follow_ups_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/features/tasks/presentation/tasks_screen.dart';
import 'package:perioxia_crm/shared/sheets/create_task_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';

import '../sales/fixtures.dart';
import '../sales/harness.dart';
import 'support.dart';

void main() {
  testWidgets('a manager gives a task to anyone below management', (
    tester,
  ) async {
    final server = crmServer()..get('/api/users', live('users'));
    await pumpScreen(
      tester,
      server,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showSheet(
              context,
              CreateTaskSheet(leadId: 2, onCreated: () {}),
            ),
            child: const Text('new'),
          ),
        ),
      ),
      role: AppRole.manager,
    );
    await tester.tap(find.text('new'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Call back');
    await tapInPage(tester, find.text('Myself'));
    expect(find.text('QA Admin'), findsNothing);
    expect(find.text('QA MD'), findsNothing);
    await tester.tap(find.text('QA Purchase').last);
    await tester.pumpAndSettle();
    await tapInPage(tester, find.text('Create Task'));
    expect(server.sent(server.writes.single)['assigned_to_id'], 5);
  });

  testWidgets('tasks say how far off they are', (tester) async {
    final row = (fixture('tasks_list')['items'] as List).first as Map;
    String day(int offset) {
      final now = DateTime.now();
      final date = DateTime(now.year, now.month, now.day + offset);
      return date.toIso8601String().substring(0, 10);
    }

    final server = crmServer()
      ..get('/api/tasks/list', {
        'items': [
          {...row, 'id': 1, 'due_date_iso': day(-3)},
        ],
        'total': 1,
      });
    await pumpScreen(
      tester,
      server,
      const TasksScreen(),
      role: AppRole.manager,
    );
    expect(find.textContaining('3 days ago'), findsOneWidget);
    expect(find.text('1 tasks · Completion: 0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an overdue follow-up shows its channel and age', (tester) async {
    final row = (fixture('follow_ups')['items'] as List).first as Map;
    final due = DateTime.now().subtract(const Duration(days: 2));
    final server = crmServer()
      ..get('/api/follow-ups', {
        'items': [
          {
            ...row,
            'scheduled_date': due.toIso8601String().substring(0, 10),
            'channel': 'call',
          },
        ],
        'total': 1,
      });
    await pumpScreen(tester, server, const FollowUpsScreen());
    expect(find.text('CALL · Confirm site visit'), findsOneWidget);
    expect(find.textContaining('2 days overdue'), findsOneWidget);
  });

  testWidgets('the lead and client lists say how many there are', (
    tester,
  ) async {
    await pumpScreen(tester, crmServer(), const LeadsListScreen());
    expect(find.text('2 Leads'), findsOneWidget);

    await pumpScreen(tester, crmServer(), const ClientsListScreen());
    expect(find.text('2 Clients'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
