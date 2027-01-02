import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/features/leads/lead_rules.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_sections.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/shared/sheets/create_lead_sheet.dart';

import 'fixtures.dart';
import 'harness.dart';

Map<String, dynamic> _lead([Map<String, dynamic> change = const {}]) => {
  ...fixture('lead_detail'),
  ...change,
};

const _screen = LeadDetailScreen(leadId: 2);

Future<SalesServer> _open(
  WidgetTester tester, {
  AppRole role = AppRole.sales,
  Map<String, dynamic> change = const {},
}) async {
  final server = salesServer()..get('/api/leads/2', _lead(change));
  await pumpScreen(tester, server, _screen, role: role);
  return server;
}

Future<void> _menu(WidgetTester tester, String choice) async {
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(choice));
  await tester.pumpAndSettle();
}

void main() {
  test('who may do what with a lead', () {
    LeadRules rules(AppRole role, Map<String, dynamic> change) => LeadRules(
      lead: LeadDetail.fromJson(_lead(change)),
      role: role,
      userId: 3,
    );

    expect(rules(AppRole.sales, {}).canWork, isTrue);
    expect(rules(AppRole.sales, {'assigned_to_id': 9}).canWork, isFalse);
    expect(rules(AppRole.sales, {'assigned_to_id': null}).canClaim, isTrue);
    expect(rules(AppRole.sales, {}).canReassign, isFalse);

    // The lead was created by a rep who still works here.
    expect(rules(AppRole.manager, {}).canReassign, isFalse);
    expect(rules(AppRole.manager, {}).canSendToPool, isFalse);
    expect(
      rules(AppRole.manager, {'assignee_active': false}).canSendToPool,
      isTrue,
    );
    expect(
      rules(AppRole.manager, {'created_by_role': 'manager'}).canReassign,
      isTrue,
    );
    expect(
      rules(AppRole.manager, {'assigned_to_id': null}).canReassign,
      isTrue,
    );
    expect(rules(AppRole.md, {}).canReassign, isTrue);

    final converted = rules(AppRole.md, {
      'status': 'Converted',
      'converted_client_id': null,
    });
    expect(converted.canReassign, isFalse);
    expect(converted.canConvert, isFalse);
    expect(converted.canMarkLost, isFalse);
    expect(converted.needsClientRecord, isTrue);
    expect(rules(AppRole.sales, {'status': 'Lost'}).canReopen, isTrue);

    expect(canSeeLeadTrash(AppRole.sales), isTrue);
    expect(canSeeLeadTrash(AppRole.purchase), isFalse);
    expect(canPurgeLeads(AppRole.manager), isFalse);
    expect(canPurgeLeads(AppRole.md), isTrue);
  });

  testWidgets('the owner sees the record and its actions', (tester) async {
    await _open(tester);
    expect(find.text('Diya Clinic 2'), findsWidgets);
    expect(find.text('Convert to Client'), findsOneWidget);
    expect(find.text('Mark as lost'), findsOneWidget);
    expect(find.text('Claim'), findsNothing);
    expect(find.text('Reassign'), findsNothing);
    await showInPage(tester, find.text('Activity Timeline'));
    await showInPage(tester, find.text('Outbound call'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a lead outside the reader\'s reach reads as such', (
    tester,
  ) async {
    final server = salesServer()
      ..get('/api/leads/2', {
        'detail': 'You do not have access to this lead',
      }, 403);
    await pumpScreen(tester, server, _screen);
    expect(find.text('You do not have access to this lead'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
  });

  testWidgets('an unowned lead offers a rep only the claim', (tester) async {
    final server = await _open(tester, change: {'assigned_to_id': null});
    expect(find.text('Convert to Client'), findsNothing);
    expect(find.byTooltip('Edit'), findsNothing);
    server.routes['POST /api/leads/2/claim'] = (_) =>
        (400, {'detail': 'This lead is already assigned'});
    final loads = server.queries('/api/leads/2').length;

    await tester.tap(find.text('Claim'));
    await tester.pumpAndSettle();

    expect(find.text('This lead is already assigned'), findsOneWidget);
    expect(server.queries('/api/leads/2').length, loads + 1);
  });

  testWidgets('convert asks first and opens the client', (tester) async {
    final server = await _open(tester);
    server.routes['POST /api/leads/2/convert'] = (_) =>
        (200, {'message': 'ok', 'client_id': 9});

    await tester.tap(find.text('Convert to Client'));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Convert'));
    await tester.pumpAndSettle();

    expect(server.writes.single.path, '/api/leads/2/convert');
    expect(find.text('page /clients/9'), findsOneWidget);
  });

  testWidgets('a refused status change shows the server\'s reason', (
    tester,
  ) async {
    final server = await _open(tester);
    server.routes['PUT /api/leads/2'] = (_) =>
        (400, {'detail': 'A converted lead cannot change status'});

    await tester.tap(find.text('Mark as lost'));
    await tester.pumpAndSettle();

    expect(server.sent(server.writes.single), {'status': 'Lost'});
    expect(find.text('A converted lead cannot change status'), findsOneWidget);
  });

  testWidgets('edit sends the four contact fields', (tester) async {
    final server = await _open(tester);
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Diya Clinic 2'),
      'Diya Care',
    );
    await tapInPage(tester, find.text('Save Changes'));

    expect(server.writes.single.method, 'PUT');
    expect(server.sent(server.writes.single), {
      'name': 'Diya Care',
      'company': 'Clinic & Co',
      'email': 'lead2@example.com',
      'phone': '9876500001',
    });
    expect(find.text('Lead updated'), findsOneWidget);
  });

  testWidgets('trash asks first, then deletes', (tester) async {
    final server = await _open(tester);
    await _menu(tester, 'Move to trash');
    expect(find.textContaining('Diya Clinic 2 to the trash?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Move to trash'));
    await tester.pumpAndSettle();

    expect(server.writes.single.method, 'DELETE');
    expect(server.writes.single.path, '/api/leads/2');
    expect(find.text('page /leads'), findsOneWidget);
  });

  testWidgets('send back to the pool asks first', (tester) async {
    final server = await _open(tester, role: AppRole.md);
    await _menu(tester, 'Back to Pool');
    await tester.tap(find.widgetWithText(FilledButton, 'Back to Pool'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/leads/2/release');
  });

  testWidgets('md reassigns to a chosen rep', (tester) async {
    final server = await _open(
      tester,
      role: AppRole.md,
      change: {'assigned_to_id': 8},
    );
    await tester.tap(find.text('Reassign'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Sales').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Assign'));
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.single), {'assigned_to_id': 3});
  });

  testWidgets('merge names both leads and asks first', (tester) async {
    final server = salesServer()
      ..get('/api/leads/duplicates', {
        'items': [
          {'id': 7, 'name': 'Diya Copy', 'email': null, 'phone': '9876500001'},
        ],
        'total': 1,
      });
    await pumpScreen(tester, server, _screen);
    await tapInPage(tester, find.text('Merge into this lead'));
    expect(find.textContaining('Merge Diya Copy (#7) into'), findsOneWidget);
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Merge'));
    await tester.pumpAndSettle();

    expect(server.writes.single.path, '/api/leads/2/merge');
    expect(server.sent(server.writes.single), {'source_id': 7});
  });

  testWidgets('add note and add tag', (tester) async {
    final server = await _open(tester);
    await _menu(tester, 'Add Note');
    await tester.enterText(find.byType(TextField), 'Call after 5');
    await tapInPage(tester, find.text('Save Note'));
    expect(server.writes.last.path, '/api/leads/2/notes');
    expect(server.sent(server.writes.last), {'content': 'Call after 5'});

    final tag = find.widgetWithText(TextField, 'Add tag');
    await showInPage(tester, tag);
    await tester.enterText(tag, 'VIP');
    await tapInPage(tester, find.byTooltip('Add tag'));
    expect(server.writes.last.path, '/api/leads/2');
    expect(server.sent(server.writes.last), {
      'tags': ['vip'],
    });
  });

  testWidgets('a task is completed from the lead', (tester) async {
    final server = await _open(tester);
    await showInPage(tester, find.text('Send proposal 1'));
    await tapInPage(tester, find.byTooltip('Mark as completed').first);
    expect(server.writes.single.path, '/api/tasks/47');
    expect(server.sent(server.writes.single), {'status': 'Completed'});
  });

  testWidgets('a new task carries the lead', (tester) async {
    final server = await _open(tester);
    await _menu(tester, 'Add Task');
    await tester.enterText(
      find.widgetWithText(TextField, 'Title *'),
      'Send brochure',
    );
    await tapInPage(tester, find.text('Create Task'));
    final body = server.sent(server.writes.single);
    expect(server.writes.single.path, '/api/tasks');
    expect(body['lead_id'], 2);
    expect(body['title'], 'Send brochure');
    expect(body['priority'], 'medium');
    expect(body['due_date'], matches(r'^\d{4}-\d{2}-\d{2}$'));
  });

  testWidgets('log a call and schedule a meeting', (tester) async {
    final server = await _open(tester);

    await tapInPage(tester, find.text('Calls'));
    await tapInPage(tester, find.widgetWithText(OutlinedButton, 'Log call'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Duration (seconds)'),
      '60',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Outcome'),
      'connected',
    );
    await tapInPage(tester, find.widgetWithText(FilledButton, 'Log call'));
    expect(server.writes.last.path, '/api/calls');
    expect(server.sent(server.writes.last), {
      'direction': 'outbound',
      'duration_seconds': 60,
      'outcome': 'connected',
      'lead_id': 2,
    });

    await tapInPage(tester, find.text('Meetings'));
    await tapInPage(
      tester,
      find.widgetWithText(OutlinedButton, 'Schedule meeting'),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Subject'), 'Survey');
    await tapInPage(
      tester,
      find.widgetWithText(FilledButton, 'Schedule meeting'),
    );
    final meeting = server.sent(server.writes.last);
    expect(server.writes.last.path, '/api/meetings');
    expect(meeting['subject'], 'Survey');
    expect(meeting['lead_id'], 2);
    expect(meeting['starts_at'], endsWith('Z'));
  });

  testWidgets('the timeline goes past its first page', (tester) async {
    final server = salesServer();
    server.routes['GET /api/timeline/lead/2'] = (_) {
      final skip = int.parse(server.uris.last.queryParameters['skip']!);
      return (
        200,
        {
          'items': [
            for (var i = skip; i < skip + 30 && i < 31; i++)
              {'id': 'note:$i', 'kind': 'note', 'title': 'Entry $i'},
          ],
          'total': 31,
        },
      );
    };
    await pumpScreen(tester, server, _screen);
    await tapInPage(tester, find.text('Load more'));
    await showInPage(tester, find.text('Entry 30'));
    expect(server.queries('/api/timeline/lead/2').last['skip'], '30');
  });

  testWidgets('ScoreBadge uses semantic color bands', (tester) async {
    final server = salesServer();
    await pumpScreen(
      tester,
      server,
      const Scaffold(
        body: Column(
          children: [
            ScoreBadge(score: 80),
            ScoreBadge(score: 50),
            ScoreBadge(score: 20),
          ],
        ),
      ),
    );
    Color colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style!.color!;
    const desk = DeskColors.light;
    expect(colorOf('Score 80'), desk.success);
    expect(colorOf('Score 50'), desk.warning);
    expect(colorOf('Score 20'), desk.textMuted);
  });

  testWidgets(
    'CreateLeadSheet defaults team_id for MD and LeadsListScreen switches to Open tab',
    (tester) async {
      final server = salesServer()
        ..get('/api/teams/mine', {
          'teams': [
            {'id': 7, 'name': 'North Team'},
            {'id': 8, 'name': 'South Team'},
          ],
          'active_team_id': null,
        })
        ..routes['POST /api/leads'] = (_) =>
            (201, {'id': 99, 'assigned_to_id': null});
      await pumpScreen(
        tester,
        server,
        const LeadsListScreen(),
        role: AppRole.md,
      );

      await tester.tap(find.byTooltip('Add Lead'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Name *'),
        'New Open Lead',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final sheetScroll = find
          .descendant(
            of: find.byType(CreateLeadSheet),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      final submit = find.widgetWithText(FilledButton, 'Create Lead');
      tester
          .state<ScrollableState>(sheetScroll)
          .position
          .jumpTo(
            tester.state<ScrollableState>(sheetScroll).position.maxScrollExtent,
          );
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(server.writes.single.path, '/api/leads');
      expect(server.sent(server.writes.single)['team_id'], 7);
      final openChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Open'),
      );
      expect(openChip.selected, isTrue);
      expect(server.queries('/api/leads').last['unassigned'], 'true');
    },
  );
}
