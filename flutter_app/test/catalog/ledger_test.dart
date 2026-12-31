import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'harness.dart';

const _ledger = '/api/ledgers/stock_register';

Map<String, dynamic> _withRows(List<Map<String, Object?>> rows) => {
  ...fixture('ledger'),
  'rows': rows,
};

const _row = <String, Object?>{
  'date': '2026-12-31',
  'product': 'Filter mesh',
  'qty_in': 60,
  'purchase_rate': 220.0,
  'invoice_id': 7,
  'id': 1,
};

void main() {
  testWidgets('index states', (tester) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.purchase, '/finance-ledgers');
    expect(find.text('Stock Register'), findsOneWidget);
    expect(find.text('View and edit'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    server.on('GET /api/ledgers', <Object>[]);
    await open(tester, server, AppRole.sales, '/finance-ledgers');
    expect(find.text('No ledgers available for your role.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    server.on('GET /api/ledgers', {'detail': 'x'}, 500);
    await open(tester, server, AppRole.sales, '/finance-ledgers');
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('rows show money and dates; listed stock cannot be changed', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on(
        'GET $_ledger',
        _withRows([
          _row,
          {'date': '2026-12-30', 'product': 'Unrecorded', 'id': -1},
        ]),
      );
    await open(
      tester,
      server,
      AppRole.purchase,
      '/finance-ledgers/stock-register',
    );
    expect(find.text('₹220'), findsOneWidget);
    expect(find.text('31 Dec 2026'), findsOneWidget);
    expect(find.text('Unrecorded'), findsOneWidget);
    expect(find.byTooltip('Delete entry'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'unrec');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Filter mesh'), findsNothing);
    expect(find.text('1 records'), findsOneWidget);
  });

  testWidgets('a view-only ledger has no write controls', (tester) async {
    final server = CatalogServer()
      ..on('GET $_ledger', {...fixture('ledger'), 'can_edit': false});
    await open(
      tester,
      server,
      AppRole.sales,
      '/finance-ledgers/stock_register',
    );
    expect(find.text('Filter mesh'), findsOneWidget);
    expect(find.text('Add entry'), findsNothing);
    expect(find.byTooltip('Edit entry'), findsNothing);
  });

  testWidgets('editing keeps untouched fields and their types', (tester) async {
    final server = CatalogServer()
      ..on('GET $_ledger', _withRows([_row]))
      ..on('PUT $_ledger/1', {'id': 1, 'data': <String, Object>{}});
    await open(
      tester,
      server,
      AppRole.purchase,
      '/finance-ledgers/stock_register',
    );
    await tapOn(tester, find.byTooltip('Edit entry'));
    await type(tester, 'Qty In', '61.5');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes.single.json, {
      'data': {
        'date': '2026-12-31',
        'product': 'Filter mesh',
        'qty_in': 61.5,
        'purchase_rate': 220.0,
        'invoice_id': 7,
      },
    });
  });

  testWidgets('a new entry is posted and an empty one is refused', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('POST $_ledger', {'id': 9, 'data': <String, Object>{}});
    await open(
      tester,
      server,
      AppRole.purchase,
      '/finance-ledgers/stock_register',
    );
    await tapOn(tester, find.text('Add entry'));
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes, isEmpty);
    expect(find.text('Fill in the entry before saving'), findsOneWidget);
    await type(tester, 'Product', 'Valve');
    await type(tester, 'Qty In', '2');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    final data = server.writes.single.json['data'] as Map;
    expect(data['product'], 'Valve');
    expect(data['qty_in'], 2);
    expect(data['remarks'], '');
    expect(data.length, 9);
  });

  testWidgets('delete is confirmed and a refusal is shown', (tester) async {
    final server = CatalogServer()
      ..on('GET $_ledger', _withRows([_row]))
      ..on('DELETE $_ledger/1', {'detail': 'No permission'}, 403);
    await open(
      tester,
      server,
      AppRole.purchase,
      '/finance-ledgers/stock_register',
    );
    await tapOn(tester, find.byTooltip('Delete entry'));
    expect(find.textContaining('31 Dec 2026 · Filter mesh'), findsOneWidget);
    await tapOn(tester, inDialog('Delete'));
    expect(server.writes.single.method, 'DELETE');
    expect(find.text('No permission'), findsOneWidget);
  });

  testWidgets('the delete confirmation names the amount', (tester) async {
    final server = CatalogServer()
      ..on('GET $_ledger', {
        ...fixture('ledger'),
        'columns': [
          {'key': 'date', 'label': 'Date', 'type': 'date'},
          {'key': 'party_name', 'label': 'Party Name'},
          {'key': 'mode', 'label': 'Mode'},
          {'key': 'amount', 'label': 'Amount', 'type': 'number'},
        ],
        'rows': [
          {
            'id': 4,
            'date': '2026-12-31',
            'party_name': 'Asha',
            'mode': 'UPI',
            'amount': 1250.5,
          },
        ],
      });
    await open(
      tester,
      server,
      AppRole.purchase,
      '/finance-ledgers/stock_register',
    );
    await tapOn(tester, find.byTooltip('Delete entry'));
    expect(find.textContaining('Asha · UPI · ₹1,250.50'), findsOneWidget);
  });
}
