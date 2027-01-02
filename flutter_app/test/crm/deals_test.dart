import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_activity_page.dart';

import '../pipeline/support.dart';
import 'support.dart';

Server _server({bool blueprint = false}) {
  final server = Server()..deals();
  server.ok('GET /api/deals/pipelines', {
    'items': [
      {
        'id': 1,
        'name': 'Sales Pipeline',
        'is_default': true,
        'blueprint_enabled': blueprint,
      },
    ],
  });
  server.ok('GET /api/saved-filters', live('saved_filters'));
  server.ok('GET /api/import/last', {'batch': null});
  return server;
}

Future<void> _menu(WidgetTester tester, String choice) async {
  await tester.tap(find.byTooltip('More actions'));
  await settle(tester);
  await tester.tap(find.text(choice));
  await settle(tester);
}

void main() {
  testWidgets('a saved view is applied and the current one saved', (
    tester,
  ) async {
    final server = _server()..ok('POST /api/saved-filters', {'id': 2});
    await pumpApp(tester, server, AppRole.sales, '/deals');

    await _menu(tester, 'Saved views');
    await tester.tap(find.text('ZZ view 8739025'));
    await settle(tester);
    expect(server.last('GET', '/api/deals/board').uri.queryParameters, {
      'view': 'rotting',
      'pipeline_id': '1',
    });

    await _menu(tester, 'Save view');
    await tester.enterText(find.byType(TextField), 'Mine');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(server.writes.single.json, {
      'name': 'Mine',
      'object_type': 'deal',
      'filters': {'view': 'rotting', 'pipeline_id': 1},
    });
  });

  testWidgets('a rep is not offered pipeline setup', (tester) async {
    await pumpApp(tester, _server(), AppRole.sales, '/deals');
    await tester.tap(find.byTooltip('More actions'));
    await settle(tester);
    expect(find.text('New pipeline'), findsNothing);
    expect(find.text('Enforce blueprint'), findsNothing);
  });

  testWidgets('the md adds a pipeline and enforces its blueprint', (
    tester,
  ) async {
    final server = _server()
      ..ok('POST /api/deals/pipelines', {'id': 1})
      ..ok('PATCH /api/deals/pipelines/1', {'id': 1});
    await pumpApp(tester, server, AppRole.md, '/deals');

    await _menu(tester, 'Enforce blueprint');
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Enforce blueprint'));
    await settle(tester);
    expect(server.writes.single.json, {'blueprint_enabled': true});

    await _menu(tester, 'New pipeline');
    await tester.enterText(find.byType(TextField), 'Renewals');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(server.writes.last.json, {'name': 'Renewals'});
  });

  testWidgets('the md sets what a stage requires', (tester) async {
    final server = _server(blueprint: true)
      ..ok('PATCH /api/deals/stages/1', {'id': 1});
    await pumpApp(tester, server, AppRole.md, '/deals');

    await tester.tap(find.text('Required to leave'));
    await settle(tester);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Client'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Amount'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(server.writes.single.json, {
      'required_fields': ['amount', 'client_id'],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('a quote gets a public link, then loses it', (tester) async {
    final quote =
        (fixture('quotes')['items'] as List).first as Map<String, dynamic>;
    final id = quote['id'];
    final server = _server()
      ..ok('POST /api/quotes/$id/share', {'url': '/p/quote/abc'})
      ..ok('DELETE /api/quotes/$id/share', null);
    server.ok('GET /api/quotes', {
      'items': [
        {...quote, 'share_active': false},
      ],
      'total': 1,
    });
    await pumpApp(tester, server, AppRole.sales, '/deals/1');

    final create = find.textContaining('Share link · ');
    await tester.scrollUntilVisible(
      create,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(create);
    await settle(tester);
    await tester.tap(create);
    await settle(tester);
    expect(server.writes.single.uri.path, '/api/quotes/$id/share');
    expect(find.textContaining('/p/quote/abc'), findsOneWidget);

    await tester.ensureVisible(find.text('Revoke link'));
    await settle(tester);
    await tester.tap(find.text('Revoke link'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
    await settle(tester);
    expect(server.writes.last.method, 'DELETE');
    expect(find.textContaining('/p/quote/abc'), findsNothing);
  });

  testWidgets('a deal\'s custom values are saved', (tester) async {
    final server = _server()
      ..ok('GET /api/custom-fields', live('custom_fields'))
      ..ok('PATCH /api/deals/1', {'id': 1});
    await pumpApp(tester, server, AppRole.sales, '/deals/1');

    final save = find.text('Save fields');
    await tester.scrollUntilVisible(
      find.byType(TextFormField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextFormField), '9');
    await tester.ensureVisible(save);
    await settle(tester);
    await tester.tap(save);
    await settle(tester);
    final field =
        (live('custom_fields')['items'] as List).first as Map<String, dynamic>;
    expect(server.writes.single.json, {
      'custom_fields': {field['field_key']: '9'},
    });
  });

  test('Deal.fromJson parses weighted_value', () {
    final deal = Deal.fromJson({
      ...fixture('deal'),
      'weighted_value': '12500.50',
    });
    expect(deal.weightedValue, 12500.5);
  });

  testWidgets(
    'deal detail shows weighted value, semantic pills, and empty trained factors',
    (tester) async {
      final server = _server();
      server.ok('GET /api/deals/1', {
        ...fixture('deal'),
        'weighted_value': 45000,
      });
      server.ok('GET /api/deals/1/score', {
        'score': 75,
        'breakdown': [
          {
            'field': 'amount',
            'operator': 'gte',
            'value': 10000,
            'points': 15,
            'matched': true,
          },
          {
            'field': 'source',
            'operator': 'eq',
            'value': 'Cold',
            'points': -5,
            'matched': true,
          },
        ],
      });
      server.ok('GET /api/deals/1/prediction', {
        'probability': 0.2,
        'model': 'logistic',
        'factors': <Object>[],
      });
      await pumpApp(tester, server, AppRole.sales, '/deals/1');

      await tester.scrollUntilVisible(
        find.text('Weighted value'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weighted value'), findsOneWidget);
      expect(find.text('₹45,000'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('No contributing factors.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      const desk = DeskColors.light;
      expect(tester.widget<Text>(find.text('75')).style!.color, desk.success);
      expect(tester.widget<Text>(find.text('+15')).style!.color, desk.success);
      expect(tester.widget<Text>(find.text('-5')).style!.color, desk.error);
      expect(tester.widget<Text>(find.text('20%')).style!.color, desk.textMuted);
      expect(find.text('No contributing factors.'), findsOneWidget);
    },
  );

  testWidgets('ActivityTile maps all 8 icons and localized labels', (
    tester,
  ) async {
    const items = [
      ('email', 'Email', Icons.mail_outline),
      ('call', 'Call', Icons.call_outlined),
      ('meeting', 'Meeting', Icons.event_outlined),
      ('task', 'Task', Icons.check_circle_outline),
      ('note', 'Note', Icons.note_outlined),
      ('follow_up', 'Follow-up', Icons.event_repeat_outlined),
      ('whatsapp', 'WhatsApp', Icons.chat_outlined),
      ('audit', 'Update', Icons.history),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              for (final (kind, _, _) in items)
                ActivityTile(ActivityItem(kind: kind, title: 'T $kind')),
            ],
          ),
        ),
      ),
    );
    for (final (kind, label, icon) in items) {
      expect(find.byIcon(icon), findsOneWidget);
      expect(find.textContaining(label), findsOneWidget);
      expect(find.text('T $kind'), findsOneWidget);
    }
  });

  testWidgets('account detail wraps ListView in RefreshIndicator and links LinkedIn', (
    tester,
  ) async {
    final server = _server()
      ..ok('GET /api/accounts/1', {
        ...fixture('account'),
        'linkedin_url': 'linkedin.com/company/acme',
      });
    await pumpApp(tester, server, AppRole.sales, '/accounts/1');
    expect(find.byType(RefreshIndicator), findsOneWidget);
    final linkedin = find.text('linkedin.com/company/acme');
    expect(linkedin, findsOneWidget);
    expect(
      find.ancestor(of: linkedin, matching: find.byType(InkWell)),
      findsWidgets,
    );
  });
}
