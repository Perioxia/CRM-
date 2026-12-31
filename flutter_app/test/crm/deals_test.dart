import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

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
}
