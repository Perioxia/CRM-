import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/task.dart';
import 'package:perioxia_crm/features/follow_ups/presentation/follow_ups_screen.dart';
import 'package:perioxia_crm/features/tasks/presentation/tasks_screen.dart';

import 'harness.dart';

Map<String, dynamic> _task(int id, String title, {DateTime? due}) => {
  'id': id,
  'title': title,
  'status': 'Pending',
  'priority': 'Medium',
  'entity': 'Asha',
  'entityType': 'Lead',
  'assignedBy': 'self',
  'due_date_iso': due == null ? null : formatApiDate(due),
};

SalesServer _tasks(List<Map<String, dynamic>> rows) =>
    salesServer()
      ..get('/api/tasks/list', {'items': rows, 'total': rows.length});

Map<String, dynamic> _followUps(DateTime day) => {
  'items': [
    {
      'id': 4,
      'lead_id': 2,
      'lead_name': 'Asha - None',
      'status': 'Pending',
      'scheduled_date': formatApiDate(day),
      'scheduled_time': '11:30 AM',
      'notes': 'Confirm visit',
    },
  ],
  'total': 1,
};

void main() {
  test('tasks are grouped by the day they fall due', () {
    final now = DateTime(2027, 1, 10, 23);
    Task task({DateTime? due, String status = 'Pending'}) =>
        Task(id: 1, title: 't', status: status, due: due);
    bool belongs(Task t, TaskTab tab, {bool manager = false}) =>
        taskBelongs(t, tab, now, manager: manager);

    expect(belongs(task(due: DateTime(2027, 1, 9)), TaskTab.overdue), isTrue);
    expect(belongs(task(due: DateTime(2027, 1, 10)), TaskTab.today), isTrue);
    expect(belongs(task(due: DateTime(2027, 1, 11)), TaskTab.upcoming), isTrue);
    expect(belongs(task(), TaskTab.upcoming), isTrue);
    expect(belongs(task(), TaskTab.upcoming, manager: true), isFalse);
    expect(belongs(task(), TaskTab.all, manager: true), isTrue);
    expect(belongs(task(status: 'Completed'), TaskTab.completed), isTrue);
    expect(belongs(task(status: 'Completed'), TaskTab.all), isFalse);
  });

  testWidgets('tasks: every page is read and today is shown first', (
    tester,
  ) async {
    final server = salesServer();
    server.routes['GET /api/tasks/list'] = (_) {
      final skip = int.parse(server.uris.last.queryParameters['skip']!);
      return (
        200,
        {
          'items': [_task(skip + 1, 'Task ${skip + 1}', due: DateTime.now())],
          'total': 2,
        },
      );
    };
    await pumpScreen(tester, server, const TasksScreen());
    expect(find.text('Task 1'), findsOneWidget);
    expect(find.text('Task 2'), findsOneWidget);
    expect(server.queries('/api/tasks/list').map((q) => q['skip']), ['0', '1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tasks: empty and error states', (tester) async {
    await pumpScreen(tester, _tasks([]), const TasksScreen());
    expect(find.text('No tasks here.'), findsOneWidget);

    final server = salesServer()
      ..get('/api/tasks/list', {'detail': 'boom'}, 500);
    await pumpScreen(tester, server, const TasksScreen());
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('tasks: completing sends the status', (tester) async {
    final server = _tasks([_task(5, 'Ring Asha', due: DateTime.now())]);
    await pumpScreen(tester, server, const TasksScreen());
    await tester.tap(find.byTooltip('Mark as completed'));
    await tester.pumpAndSettle();
    expect(server.writes.single.method, 'PUT');
    expect(server.writes.single.path, '/api/tasks/5');
    expect(server.sent(server.writes.single), {'status': 'Completed'});
  });

  testWidgets('tasks: the lead behind a task opens', (tester) async {
    final server = _tasks([_task(5, 'Ring Asha', due: DateTime.now())])
      ..get('/api/tasks/5', {'id': 5, 'lead_id': 2, 'client_id': null});
    await pumpScreen(tester, server, const TasksScreen());
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    expect(find.text('page /leads/2'), findsOneWidget);
  });

  testWidgets('tasks: a manager assigns through the manager route', (
    tester,
  ) async {
    final server = _tasks([]);
    await pumpScreen(
      tester,
      server,
      const TasksScreen(),
      role: AppRole.manager,
    );
    await tester.tap(find.byTooltip('New Task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title *'), 'Visit');
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Sales').last);
    await tester.pumpAndSettle();
    await tapInPage(tester, find.text('Create & notify'));

    expect(server.writes.single.path, '/api/manager/tasks');
    final query = server.uris.lastWhere((u) => u.path == '/api/manager/tasks');
    expect(query.queryParameters, {
      'title': 'Visit',
      'assignee_id': '3',
      'due_date': formatApiDate(DateTime.now().add(const Duration(days: 1))),
      'priority': 'medium',
    });
  });

  testWidgets('follow-ups: grouped, with a filter', (tester) async {
    final server = salesServer()
      ..get(
        '/api/follow-ups',
        _followUps(DateTime.now().subtract(const Duration(days: 2))),
      );
    await pumpScreen(tester, server, const FollowUpsScreen());
    expect(find.text('Overdue (1)'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Today'));
    await tester.pumpAndSettle();
    expect(find.text('All clear'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('follow-ups: error state', (tester) async {
    final server = salesServer()
      ..get('/api/follow-ups', {'detail': 'Not allowed'}, 403);
    await pumpScreen(tester, server, const FollowUpsScreen());
    expect(find.text('Not allowed'), findsOneWidget);
  });

  testWidgets('follow-ups: complete needs an outcome and shows refusals', (
    tester,
  ) async {
    final server = salesServer()
      ..get('/api/follow-ups', _followUps(DateTime.now()));
    server.routes['POST /api/follow-ups/4/complete'] = (_) =>
        (403, {'detail': 'You cannot complete this follow-up'});
    await pumpScreen(tester, server, const FollowUpsScreen());

    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
    await tester.pumpAndSettle();
    expect(find.text('Enter what happened'), findsOneWidget);
    expect(server.writes, isEmpty);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Will call back');
    await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.single), {'outcome': 'Will call back'});
    expect(find.text('You cannot complete this follow-up'), findsOneWidget);
  });

  testWidgets('follow-ups: reschedule keeps the time', (tester) async {
    final today = DateTime.now();
    final server = salesServer()..get('/api/follow-ups', _followUps(today));
    await pumpScreen(tester, server, const FollowUpsScreen());
    await tester.tap(find.text('Reschedule'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/follow-ups/4/reschedule');
    expect(server.sent(server.writes.single), {
      'new_date': formatApiDate(today),
      'new_time': '11:30',
    });
  });

  testWidgets('follow-ups: create picks a lead by name', (tester) async {
    final server = salesServer();
    await pumpScreen(tester, server, const FollowUpsScreen());
    await tester.tap(find.byTooltip('New follow-up'));
    await tester.pumpAndSettle();
    expect(server.queries('/api/leads').last['claimed'], 'true');
    await tapInPage(tester, find.text('Arjun Logistics 45'));
    await tapInPage(tester, find.text('Create Follow-up'));

    expect(server.writes.single.path, '/api/follow-ups');
    expect(server.sent(server.writes.single), {
      'lead_id': 45,
      'scheduled_date': formatApiDate(
        DateTime.now().add(const Duration(days: 1)),
      ),
      'scheduled_time': '10:00',
    });
  });
}
