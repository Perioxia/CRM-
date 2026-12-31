import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'support.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

Server _server() {
  final server = Server();
  server.ok('GET /api/accounts', fixture('accounts'));
  server.ok('GET /api/accounts/1', fixture('account'));
  server.ok('GET /api/forecasting/report', fixture('forecast'));
  return server;
}

void main() {
  testWidgets('accounts list searches, and has empty and error states', (
    tester,
  ) async {
    final server = _server();
    server.routes['GET /api/accounts'] = (403, {'detail': 'No company'});
    await pumpApp(tester, server, AppRole.sales, '/accounts');
    expect(find.text('No company'), findsOne);
    server.ok('GET /api/accounts', fixture('accounts'));
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.text('Blue Lotus Interiors'), findsOne);
    expect(find.text('1 contact'), findsNWidgets(2));

    server.ok('GET /api/accounts', {'items': [], 'total': 0});
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('No accounts match'), findsOne);
    expect(server.last('GET', '/api/accounts').uri.queryParameters, {
      'search': 'zzz',
    });
  });

  testWidgets('create and edit send only filled or changed fields', (
    tester,
  ) async {
    tallScreen(tester);
    final server = _server();
    server.routes['POST /api/accounts'] = (201, fixture('account'));
    server.ok('PATCH /api/accounts/1', fixture('account'));
    server.ok('GET /api/accounts/3', fixture('account'));
    await pumpApp(tester, server, AppRole.manager, '/accounts');
    await tester.tap(find.byTooltip('Add account'));
    await settle(tester);
    await tester.enterText(field('Name *'), 'Konkan Trial');
    await tapAndSettle(tester, button('Save'));
    expect(server.writes.single.json, {'name': 'Konkan Trial'});

    await tapAndSettle(tester, find.text('Blue Lotus Interiors'));
    await tapAndSettle(tester, button('Edit'));
    await tester.enterText(field('Phone'), '');
    await tester.enterText(field('Website'), 'example.com');
    await tapAndSettle(tester, button('Save'));
    expect(server.writes.last.json, {'website': 'example.com', 'phone': null});
  });

  testWidgets('delete names the account and shows why it was refused', (
    tester,
  ) async {
    tallScreen(tester);
    final server = _server();
    server.routes['DELETE /api/accounts/1'] = (
      409,
      {'detail': 'Unlink contacts before deleting this account'},
    );
    await pumpApp(tester, server, AppRole.md, '/accounts/1');
    await tapAndSettle(tester, button('Delete'));
    expect(find.textContaining('Delete Sahyadri Hospitals?'), findsOne);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: button('Delete')),
    );
    await settle(tester);
    expect(find.text('Unlink contacts before deleting this account'), findsOne);
    expect(find.text('Sahyadri Hospitals'), findsOne);
  });

  testWidgets('sales reads an account but cannot change it', (tester) async {
    tallScreen(tester);
    await pumpApp(tester, _server(), AppRole.sales, '/accounts/1');
    expect(find.text('Neel Motors'), findsOne);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Enrich'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('a manager sets a quota', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.ok('PUT /api/forecasting/quotas', {'id': 1});
    await pumpApp(tester, server, AppRole.manager, '/forecast');
    expect(find.text('₹29,84,000'), findsOne);
    expect(find.text('—'), findsNWidgets(2));
    await tapAndSettle(tester, button('Set quota'));
    await tester.enterText(find.byType(TextFormField), '-5');
    await tester.tap(button('Save'));
    await settle(tester);
    expect(find.text('Enter an amount of 0 or more'), findsOne);
    await tester.enterText(find.byType(TextFormField), '5,00,000');
    await tester.tap(button('Save'));
    await settle(tester);
    final sent = server.writes.single.json;
    final now = DateTime.now().toUtc();
    expect(sent, {
      'user_id': 3,
      'year': now.year,
      'month': now.month,
      'amount': '500000',
    });
  });

  testWidgets('forecast is read-only for sales and can be empty', (
    tester,
  ) async {
    final server = _server();
    await pumpApp(tester, server, AppRole.sales, '/forecast');
    expect(find.text('Set quota'), findsNothing);
    server.ok('GET /api/forecasting/report', {'items': []});
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await settle(tester);
    final month = DateTime.now().toUtc().month;
    final other = month == 1 ? 2 : month - 1;
    await tester.tap(find.text(_months[other - 1]).last);
    await settle(tester);
    expect(find.text('No users in scope for this period.'), findsOne);
    expect(
      server
          .last('GET', '/api/forecasting/report')
          .uri
          .queryParameters['month'],
      '$other',
    );
  });
}
