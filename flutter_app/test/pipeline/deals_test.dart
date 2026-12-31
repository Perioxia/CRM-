import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'support.dart';

const _refusedMove = {
  'detail': 'Schedule a next task or meeting before moving this deal',
};

Future<void> _move(WidgetTester tester, String stage) async {
  await tester.tap(find.byTooltip('Move to stage').first);
  await settle(tester);
  await tester.tap(find.widgetWithText(ListTile, stage));
  await settle(tester);
}

void main() {
  testWidgets('board shows loading, then stages and deals', (tester) async {
    final server = Server()..deals();
    await pumpApp(tester, server, AppRole.sales, '/deals');

    expect(find.text('Qualification (2)'), findsOneWidget);
    expect(find.text('AMC renewal #1'), findsOneWidget);
    expect(find.text('₹1,25,000'), findsOneWidget);
    expect(find.textContaining('Total ₹25,35,000'), findsOneWidget);
    expect(server.last('GET', '/api/deals/board').uri.query, isEmpty);

    await tester.tap(find.text('Rotting'));
    await settle(tester);
    expect(server.last('GET', '/api/deals/board').uri.queryParameters, {
      'view': 'rotting',
    });
  });

  testWidgets('board error can be retried, and an empty stage says so', (
    tester,
  ) async {
    final server = Server()..deals();
    server.routes['GET /api/deals/board'] = (403, {'detail': 'Not yours'});
    await pumpApp(tester, server, AppRole.manager, '/deals');
    expect(find.text('Not yours'), findsOneWidget);

    server.ok('GET /api/deals/board', {
      'pipeline_id': 1,
      'stages': [
        {
          'stage_id': 1,
          'name': 'Qualification',
          'required_fields': <String>[],
          'deals': [],
        },
      ],
      'open_forecast': '0.00',
      'won_value': '0.00',
    });
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.text('No deals yet'), findsOneWidget);
  });

  testWidgets('a refused move leaves the card where it was and says why', (
    tester,
  ) async {
    final server = Server()..deals();
    server.routes['PATCH /api/deals/1/stage'] = (400, _refusedMove);
    await pumpApp(tester, server, AppRole.sales, '/deals');

    await _move(tester, 'Proposal');
    expect(server.writes.single.json, {'stage_id': 2});
    expect(find.text('Deal not moved'), findsOneWidget);
    expect(
      find.text('Schedule a next task or meeting before moving this deal'),
      findsOneWidget,
    );
    expect(find.text('Schedule next step'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('Qualification (2)'), findsOneWidget);
    expect(find.text('AMC renewal #1'), findsOneWidget);
  });

  testWidgets('blueprint refusals name the missing fields', (tester) async {
    final server = Server()..deals();
    server.routes['PATCH /api/deals/1/stage'] = (
      400,
      {
        'detail': {
          'message': 'missing required fields to leave this stage',
          'missing_fields': ['amount', 'expected_close'],
        },
      },
    );
    await pumpApp(tester, server, AppRole.sales, '/deals');

    await _move(tester, 'Proposal');
    expect(
      find.text(
        'missing required fields to leave this stage: Amount, Expected Close',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an accepted move reloads the board and keeps the open tab', (
    tester,
  ) async {
    final server = Server()..deals();
    server.ok('PATCH /api/deals/1/stage', fixture('deal'));
    await pumpApp(tester, server, AppRole.sales, '/deals');
    final loads = server.requests
        .where((r) => r.uri.path == '/api/deals/board')
        .length;

    await _move(tester, 'Proposal');
    expect(find.text('Moved to Proposal'), findsOneWidget);
    expect(
      server.requests.where((r) => r.uri.path == '/api/deals/board').length,
      loads + 1,
    );
    expect(find.text('AMC renewal #1'), findsOneWidget);
  });

  testWidgets('a write on the detail page reloads the board and list below', (
    tester,
  ) async {
    final server = Server()..deals();
    server.ok('PATCH /api/deals/1/stage', fixture('deal'));
    await pumpApp(tester, server, AppRole.sales, '/deals');
    int loads(String path) =>
        server.requests.where((r) => r.uri.path == path).length;

    for (final (view, path) in const [
      (null, '/api/deals/board'),
      ('List view', '/api/deals'),
    ]) {
      if (view != null) {
        await tester.tap(find.byTooltip(view));
        await settle(tester);
      }
      router.push('/deals/1');
      await settle(tester);
      final before = loads(path);
      await tapAndSettle(tester, button('Move stage'));
      await tester.tap(find.widgetWithText(ListTile, 'Proposal'));
      await settle(tester);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(loads(path), greaterThan(before), reason: path);
    }
  });

  testWidgets('the board stays on its stage while it reloads', (tester) async {
    final server = Server()..deals();
    server.ok('PATCH /api/deals/4/stage', fixture('deal'));
    final board = fixture('board');
    final stages = board['stages'] as List;
    (stages[1] as Map)['deals'] = [
      {
        ...fixture('deal'),
        'id': 4,
        'title': 'Second stage deal',
        'stage_id': 2,
      },
    ];
    server.ok('GET /api/deals/board', board);
    await pumpApp(tester, server, AppRole.sales, '/deals');
    await tester.tap(find.text('Proposal (1)'));
    await settle(tester);
    await _move(tester, 'Qualification');
    expect(find.text('Second stage deal').hitTestable(), findsOneWidget);
  });

  testWidgets('the list loads further pages and filters by view', (
    tester,
  ) async {
    final server = Server()..deals();
    await pumpApp(tester, server, AppRole.md, '/deals');
    await tester.tap(find.byTooltip('List view'));
    await settle(tester);
    final query = server.last('GET', '/api/deals').uri.queryParameters;
    expect(query['limit'], '30');
    expect(query['skip'], isNotNull);
    expect(
      server.requests
          .where((r) => r.uri.path == '/api/deals')
          .map((r) => r.uri.queryParameters['skip']),
      containsAll(['0', '2']),
    );
  });

  testWidgets('new deal sends only what was entered', (tester) async {
    tallScreen(tester);
    final server = Server()..deals();
    server.routes['POST /api/deals'] = (201, fixture('deal'));
    await pumpApp(tester, server, AppRole.sales, '/deals');
    await tester.tap(find.byTooltip('New Deal'));
    await settle(tester);

    await tapAndSettle(tester, button('Add Deal'));
    expect(find.text('Title is required'), findsOneWidget);
    expect(server.writes, isEmpty);

    await tester.enterText(field('Title *'), 'Pipeline test deal');
    await tester.enterText(field('Amount (₹, optional)'), '1,50,000.50');
    await tapAndSettle(tester, button('Add Deal'));
    expect(server.writes.single.json, {
      'title': 'Pipeline test deal',
      'amount': '150000.50',
    });
    expect(find.text('Deal created'), findsOneWidget);
  });

  testWidgets('editing does not resend an unchanged amount', (tester) async {
    tallScreen(tester);
    final server = Server()..deals();
    server.ok('PATCH /api/deals/1', fixture('deal'));
    await pumpApp(tester, server, AppRole.sales, '/deals/1');
    await tapAndSettle(tester, button('Edit'));
    await tester.enterText(field('Probability % (optional)'), '35');
    await tapAndSettle(tester, button('Save'));
    expect(server.writes.single.json, {'probability': 35});
  });

  testWidgets('detail shows score, prediction, quotes and next step', (
    tester,
  ) async {
    tallScreen(tester);
    final server = Server()..deals();
    await pumpApp(tester, server, AppRole.sales, '/deals/1');
    expect(find.text('No scoring rules configured.'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Sahyadri Clinic'), findsOneWidget);
    expect(find.text('Quote 4'), findsOneWidget);
    expect(find.text('created'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(server.last('GET', '/api/quotes').uri.queryParameters, {
      'deal_id': '1',
    });
  });

  testWidgets('a deal the role cannot open shows the reason', (tester) async {
    final server = Server()..deals();
    server.routes['GET /api/deals/1'] = (
      403,
      {'detail': 'You do not have access to this deal'},
    );
    await pumpApp(tester, server, AppRole.sales, '/deals/1');
    expect(find.text('You do not have access to this deal'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('next step posts a task on the deal', (tester) async {
    tallScreen(tester);
    final server = Server()..deals();
    server.routes['POST /api/tasks'] = (201, {'id': 9});
    await pumpApp(tester, server, AppRole.sales, '/deals/1');
    await tapAndSettle(tester, button('Schedule next step'));
    await tester.enterText(field('Task title'), 'Call back');
    await tapAndSettle(tester, button('Add next task'));
    final sent = server.writes.single.json;
    expect(sent.keys, ['title', 'due_date', 'deal_id', 'assigned_to_id']);
    expect(sent['title'], 'Call back');
    expect(sent['deal_id'], 1);
    expect(sent['assigned_to_id'], 3);
    expect(sent['due_date'], matches(r'^\d{4}-\d{2}-\d{2}$'));
  });

  for (final (label, confirm, path) in const [
    ('Approve', 'Approve deal?', '/api/deals/1/approve'),
    ('Reject', 'Reject deal?', '/api/deals/1/reject'),
  ]) {
    testWidgets('MD can $label a pending deal after confirming', (
      tester,
    ) async {
      tallScreen(tester);
      final server = Server()..deals();
      server.ok('GET /api/deals/1', {
        ...fixture('deal'),
        'approval_status': 'pending',
      });
      server.ok('POST $path', fixture('deal'));
      await pumpApp(tester, server, AppRole.md, '/deals/1');

      await tapAndSettle(tester, button(label));
      expect(find.text(confirm), findsOneWidget);
      expect(server.writes, isEmpty);
      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: button(label)),
      );
      await settle(tester);
      expect(server.writes.single.uri.path, path);
      expect(server.writes.single.body, isEmpty);
    });
  }

  testWidgets('a manager is told to wait for approval', (tester) async {
    tallScreen(tester);
    final server = Server()..deals();
    server.ok('GET /api/deals/1', {
      ...fixture('deal'),
      'approval_status': 'pending',
    });
    await pumpApp(tester, server, AppRole.manager, '/deals/1');
    expect(find.textContaining('Waiting for admin or MD'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
  });
}
