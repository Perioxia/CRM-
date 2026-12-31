import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_trash_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/unassigned_pool_screen.dart';

import '../net/fake_server.dart';
import 'fixtures.dart';
import 'harness.dart';

Map<String, dynamic> _pool() {
  final row = Map<String, dynamic>.from(
    (fixture('leads')['items'] as List).first as Map,
  )..addAll({'assigned_to_id': null, 'assigned_to_name': null});
  return {
    'items': [row],
    'total': 1,
  };
}

void main() {
  testWidgets('leads list shows the rows the server returns as "items"', (
    tester,
  ) async {
    final server = salesServer();
    await pumpScreen(tester, server, const LeadsListScreen());

    expect(find.text('Arjun Logistics 45'), findsOneWidget);
    expect(server.queries('/api/leads').first, {
      'skip': '0',
      'limit': '50',
      'claimed': 'true',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('leads list: loading', (tester) async {
    final server = salesServer();
    final answer = Completer<Reply>();
    server.routes['GET /api/leads'] = (_) => answer.future;
    await pumpScreen(tester, server, const LeadsListScreen(), settle: false);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    answer.complete((200, {...fixture('leads'), 'total': 2}));
    await tester.pumpAndSettle();
  });

  testWidgets('leads list: empty', (tester) async {
    final server = salesServer()
      ..get('/api/leads', {'items': <Object>[], 'total': 0});
    await pumpScreen(tester, server, const LeadsListScreen());
    expect(find.text('No leads found in this view.'), findsOneWidget);
  });

  testWidgets('leads list: a server refusal can be retried', (tester) async {
    final server = salesServer()
      ..get('/api/leads', {'detail': 'Not allowed'}, 403);
    await pumpScreen(tester, server, const LeadsListScreen());
    expect(find.text('Not allowed'), findsOneWidget);

    server.get('/api/leads', {...fixture('leads'), 'total': 2});
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Arjun Logistics 45'), findsOneWidget);
  });

  testWidgets('leads list: a missing "items" key is an error, not empty', (
    tester,
  ) async {
    final server = salesServer()
      ..get('/api/leads', {'leads': <Object>[], 'total': 0});
    await pumpScreen(tester, server, const LeadsListScreen());
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('No leads found in this view.'), findsNothing);
  });

  testWidgets('leads list reaches every page, filters and searches', (
    tester,
  ) async {
    final rows = fixture('leads')['items'] as List;
    final server = salesServer();
    server.routes['GET /api/leads'] = (_) {
      final skip = int.parse(server.uris.last.queryParameters['skip']!);
      final row = Map<String, dynamic>.from(rows.first as Map)
        ..addAll({'id': skip + 1, 'name': 'Lead ${skip + 1}'});
      return (
        200,
        {
          'items': [row],
          'total': 3,
        },
      );
    };
    await pumpScreen(tester, server, const LeadsListScreen());
    expect(
      server.queries('/api/leads').map((q) => q['skip']),
      containsAll(['0', '1', '2']),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(server.queries('/api/leads').last['unassigned'], 'true');
    expect(server.queries('/api/leads').last, isNot(contains('claimed')));

    await tester.tap(find.byTooltip('Filter by status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lost').last);
    await tester.pumpAndSettle();
    expect(server.queries('/api/leads').last['status'], 'Lost');

    await tester.enterText(find.byType(TextField), 'asha');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(server.queries('/api/leads').last['search'], 'asha');
    expect(tester.takeException(), isNull);
  });

  testWidgets('only a manager or md is offered the trash', (tester) async {
    await pumpScreen(tester, salesServer(), const LeadsListScreen());
    expect(find.byTooltip('Trash'), findsNothing);
    await pumpScreen(
      tester,
      salesServer(),
      const LeadsListScreen(),
      role: AppRole.manager,
    );
    expect(find.byTooltip('Trash'), findsOneWidget);
  });

  testWidgets('a lead someone else claimed shows why and reloads the pool', (
    tester,
  ) async {
    final server = salesServer()..get('/api/leads', _pool());
    server.routes['POST /api/leads/45/claim'] = (_) {
      server.get('/api/leads', {'items': <Object>[], 'total': 0});
      return (400, {'detail': 'This lead is already assigned'});
    };
    await pumpScreen(tester, server, const UnassignedPoolScreen());
    expect(server.queries('/api/leads').first['unassigned'], 'true');

    await tester.tap(find.text('Claim'));
    await tester.pumpAndSettle();

    expect(find.text('This lead is already assigned'), findsOneWidget);
    expect(find.text('Pool is clear'), findsOneWidget);
    expect(server.writes.single.path, '/api/leads/45/claim');
  });

  testWidgets('claim cannot be tapped twice', (tester) async {
    final server = salesServer()..get('/api/leads', _pool());
    final answer = Completer<Reply>();
    server.routes['POST /api/leads/45/claim'] = (_) => answer.future;
    await pumpScreen(tester, server, const UnassignedPoolScreen());

    await tester.tap(find.text('Claim'));
    await tester.pump();
    await tester.tap(find.text('Claim'), warnIfMissed: false);
    answer.complete((200, {'message': 'ok'}));
    await tester.pumpAndSettle();

    expect(server.writes, hasLength(1));
    expect(find.text('Lead claimed.'), findsOneWidget);
  });

  testWidgets('a manager assigns from the pool only if still unassigned', (
    tester,
  ) async {
    final server = salesServer()..get('/api/leads', _pool());
    server.routes['PUT /api/leads/45'] = (_) =>
        (409, {'detail': 'This lead was already assigned to someone else'});
    await pumpScreen(
      tester,
      server,
      const UnassignedPoolScreen(),
      role: AppRole.manager,
    );
    expect(find.text('Claim'), findsNothing);
    final loads = server.queries('/api/leads').length;

    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Sales').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Assign'));
    await tester.pumpAndSettle();

    expect(server.sent(server.writes.single), {
      'assigned_to_id': 3,
      'only_if_unassigned': true,
    });
    expect(
      find.text('This lead was already assigned to someone else'),
      findsOneWidget,
    );
    expect(server.queries('/api/leads').length, greaterThan(loads));
  });

  testWidgets('a manager restores but cannot delete for good', (tester) async {
    final server = salesServer();
    await pumpScreen(
      tester,
      server,
      const LeadTrashScreen(),
      role: AppRole.manager,
    );
    expect(find.text('Priya Studio 46'), findsOneWidget);
    expect(find.text('Delete forever'), findsNothing);

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/leads/46/restore');
    expect(server.queries('/api/leads/trash'), hasLength(2));
  });

  testWidgets('md deletes for good only after confirming', (tester) async {
    final server = salesServer();
    await pumpScreen(tester, server, const LeadTrashScreen(), role: AppRole.md);

    await tester.tap(find.text('Delete forever'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Priya Studio 46?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);

    await tester.tap(find.text('Delete forever'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete forever'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/leads/46/purge');
  });

  testWidgets('trash: a rep is refused without asking the server', (
    tester,
  ) async {
    final server = salesServer();
    await pumpScreen(tester, server, const LeadTrashScreen());
    expect(find.text('You do not have permission to do this.'), findsOneWidget);
    expect(server.queries('/api/leads/trash'), isEmpty);
  });

  testWidgets('trash: empty and error states', (tester) async {
    final server = salesServer()
      ..get('/api/leads/trash', {'items': <Object>[], 'total': 0});
    await pumpScreen(tester, server, const LeadTrashScreen(), role: AppRole.md);
    expect(find.text('Trash is empty.'), findsOneWidget);

    final failing = salesServer()
      ..get('/api/leads/trash', {'detail': 'boom'}, 500);
    await pumpScreen(
      tester,
      failing,
      const LeadTrashScreen(),
      role: AppRole.md,
    );
    expect(find.text('Retry'), findsOneWidget);
  });
}
