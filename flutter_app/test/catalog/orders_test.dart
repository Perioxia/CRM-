import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'harness.dart';

Map<String, dynamic> _invoice(Map<String, Object?> changes) => {
  ...fixture('invoice'),
  ...changes,
};

void main() {
  testWidgets('list states, filter, search and the sales create button', (
    tester,
  ) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.sales, '/orders');
    expect(find.text('Neel Motors'), findsOneWidget);
    expect(find.text('₹8,844.10'), findsOneWidget);
    expect(find.text('Create Order'), findsOneWidget);

    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Paid'));
    expect(server.requests.last.query['status'], 'Paid');
    await tester.enterText(find.byType(TextField), 'neel');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(server.requests.last.query['search'], 'neel');

    server.on('GET /api/invoices', {'detail': 'x'}, 500);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Draft'));
    expect(find.text('Retry'), findsOneWidget);
    server.on('GET /api/invoices', {'items': <Object>[], 'total': 0});
    await tapOn(tester, find.text('Retry'));
    expect(find.text('No orders found'), findsOneWidget);
  });

  testWidgets('other roles get no create button', (tester) async {
    await open(tester, CatalogServer(), AppRole.md, '/invoices');
    expect(find.text('Neel Motors'), findsOneWidget);
    expect(find.text('Create Order'), findsNothing);
  });

  testWidgets('team orders read the manager endpoint', (tester) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.manager, '/manager-orders');
    expect(find.textContaining('QA Sales'), findsWidgets);
    expect(server.requests.single.path, '/api/manager/invoices');
  });

  testWidgets('detail shows the server amounts and GST split', (tester) async {
    final server = CatalogServer()
      ..on(
        'GET /api/invoices/1',
        _invoice({'tax_mode': 'intra', 'cgst': 134.91, 'sgst': 134.91}),
      );
    await open(tester, server, AppRole.sales, '/invoices/1');
    expect(find.text('CGST'), findsOneWidget);
    expect(find.text('₹134.91'), findsNWidgets(2));
    expect(find.text('₹1,768.82'), findsOneWidget);
    expect(find.text('₹1,499'), findsNWidgets(2));
  });

  testWidgets('another team invoice shows the server refusal', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/invoices/1', {'detail': 'Access denied'}, 403);
    await open(tester, server, AppRole.manager, '/invoices/1');
    expect(find.text('Access denied'), findsOneWidget);
  });

  testWidgets('the PDF is downloaded with auth and shared', (tester) async {
    final sharer = FakeSharer();
    final server = CatalogServer()
      ..on('GET /api/invoices/1/pdf', Uint8List.fromList([1, 2, 3]));
    await open(tester, server, AppRole.sales, '/invoices/1', sharer: sharer);
    await tapOn(tester, find.text('Share PDF'));
    expect(sharer.files, [('DRAFT-661C3CED.pdf', 3)]);

    server.on(
      'GET /api/invoices/1/pdf',
      Uint8List.fromList(utf8.encode('{"detail":"Access denied to this"}')),
      403,
    );
    await tapOn(tester, find.text('Share PDF'));
    expect(find.text('Access denied to this'), findsOneWidget);
  });

  testWidgets('share link, regenerate, revoke and payment link', (
    tester,
  ) async {
    final sharer = FakeSharer();
    final server = CatalogServer()
      ..on('POST /api/invoices/1/share', {'url': '/p/invoice/abc'})
      ..on('DELETE /api/invoices/1/share', null, 204)
      ..on('POST /api/invoices/1/payment-link', {'payment_url': '/p/pay/xyz'});
    await open(tester, server, AppRole.sales, '/invoices/1', sharer: sharer);
    server.on('GET /api/invoices/1', _invoice({'share_active': true}));
    await tapOn(tester, find.text('Client share link'));
    expect(find.textContaining('/p/invoice/abc'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Share link'));
    expect(sharer.texts.single, endsWith('/p/invoice/abc'));
    expect(sharer.texts.single, startsWith('https://'));

    await tapOn(tester, find.text('Regenerate link'));
    await tapOn(tester, inDialog('Cancel'));
    expect(server.writes.length, 1);
    await tapOn(tester, find.text('Revoke link'));
    await tapOn(tester, inDialog('Revoke'));
    expect(server.writes.last.method, 'DELETE');

    await tapOn(tester, find.text('Payment link'));
    expect(
      find.textContaining('DRAFT-661C3CED, ₹1,768.82, Sahyadri Clinic'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Create link'));
    expect(server.writes.last.path, '/api/invoices/1/payment-link');
    expect(find.textContaining('/p/pay/xyz'), findsOneWidget);
  });

  for (final status in ['Draft', 'Paid']) {
    testWidgets('a $status invoice offers no payment link', (tester) async {
      final server = CatalogServer()
        ..on('GET /api/invoices/1', _invoice({'status': status}));
      await open(tester, server, AppRole.sales, '/invoices/1');
      expect(find.text('Payment link'), findsNothing);
    });
  }

  testWidgets('IRN and accounting sync confirm and show refusals', (
    tester,
  ) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..on(
        'GET /api/invoices/1',
        _invoice({
          'seller_gstin': '27ABCDE1234F1Z5',
          'buyer_gstin': '27ABCDE1234F2Z4',
        }),
      )
      ..replies['POST /api/invoices/1/einvoice'] = ((_) => gate.future)
      ..on('POST /api/invoices/1/sync', {
        'detail': 'No accounting connection',
      }, 400);
    await open(tester, server, AppRole.md, '/invoices/1');
    expect(find.text('Not synced'), findsOneWidget);

    await tapOn(tester, find.text('Generate IRN'));
    await tester.tap(inDialog('Generate IRN'));
    await tester.pump(const Duration(seconds: 1));
    expect(enabled(tester, 'Generate IRN'), isFalse);
    expect(enabled(tester, 'Sync to accounting'), isFalse);
    gate.complete((200, {}));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/invoices/1/einvoice');

    await tapOn(tester, find.text('Sync to accounting'));
    await tapOn(tester, inDialog('Sync'));
    expect(find.text('No accounting connection'), findsOneWidget);
    expect(server.writes.length, 2);
  });

  testWidgets('creating an order sends lines and leaves GST to the server', (
    tester,
  ) async {
    final server = CatalogServer()..on('POST /api/invoices', {'id': 1}, 201);
    await open(tester, server, AppRole.sales, '/orders');
    await tapOn(tester, find.text('Create Order'));
    await tapOn(tester, find.text('Choose client'));
    await tapOn(tester, find.widgetWithText(ListTile, 'Neel Motors'));

    // A catalog pick takes the price from the price book.
    await tapOn(tester, find.text('Choose product'));
    server.on('GET /api/products', fixture('products'));
    await tapOn(tester, find.widgetWithText(ListTile, 'Annual contract'));
    await tapOn(tester, find.text('Add line'));
    await tapOn(tester, find.byType(TextFormField).at(4));
    await tester.enterText(find.byType(TextFormField).at(4), 'Visit');
    await tester.enterText(find.byType(TextFormField).at(5), '2');
    await tester.enterText(find.byType(TextFormField).at(6), '1499.5');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Create Order'));
    expect(
      find.textContaining('Order for Neel Motors, 2 line(s).'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Create'));

    expect(server.sent('POST', '/api/invoices').single.json, {
      'client_id': 4,
      'price_book_id': 1,
      'items': [
        {
          'description': 'Annual contract',
          'quantity': 1,
          'unit_price': 125000,
          'hsn': '9987',
          'product_id': 3,
          'stock_item_id': null,
        },
        {
          'description': 'Visit',
          'quantity': 2,
          'unit_price': 1499.5,
          'hsn': null,
          'product_id': null,
          'stock_item_id': null,
        },
      ],
      'discount': 0,
      'due_days': 30,
    });
    // The new order opens with the server's figures.
    expect(find.text('₹1,768.82'), findsOneWidget);
  });

  testWidgets('a price book price replaces the list price', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/products', {
        'items': [fixture('product')],
        'total': 1,
      });
    await open(tester, server, AppRole.sales, '/orders');
    await tapOn(tester, find.text('Create Order'));
    await tapOn(tester, find.text('Choose product'));
    await tapOn(tester, find.widgetWithText(ListTile, 'AC service visit'));
    expect(find.text('1299.5'), findsOneWidget);
  });

  testWidgets('a failed price book switch keeps the applied one', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/price-books', {
        'items': [
          {'id': 1, 'name': 'Retail', 'is_default': true},
          {'id': 2, 'name': 'Dealer', 'is_default': false},
        ],
      })
      ..on('GET /api/price-books/2', {'detail': 'Price book not found'}, 404);
    await open(tester, server, AppRole.sales, '/orders');
    await tapOn(tester, find.text('Create Order'));
    await tapOn(tester, find.byType(DropdownButton<int?>));
    await tapOn(tester, find.text('Dealer').last);
    expect(find.text('Price book not found'), findsOneWidget);
    expect(
      tester
          .widget<DropdownButton<int?>>(find.byType(DropdownButton<int?>))
          .value,
      1,
    );
  });

  testWidgets('switching team drops what was picked', (tester) async {
    await open(tester, CatalogServer(), AppRole.sales, '/orders');
    await tapOn(tester, find.text('Create Order'));
    await tapOn(tester, find.text('Choose client'));
    await tapOn(tester, find.widgetWithText(ListTile, 'Neel Motors'));
    await type(tester, 'Description', 'Old team line');

    ProviderScope.containerOf(tester.element(find.text('Add line')))
        .read(dataScopeProvider.notifier)
        .reset();
    await tester.pumpAndSettle();

    expect(find.text('Choose client'), findsOneWidget);
    expect(find.text('Old team line'), findsNothing);
  });
}
