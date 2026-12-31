import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'support.dart';

Server _server({Map<String, Object?> changes = const {}}) {
  final server = Server()..deals();
  server.ok('GET /api/quotes/1', {...fixture('quote'), ...changes});
  server.ok('GET /api/quote-plans', {
    'items': [
      {
        'id': 7,
        'name': 'Care plan',
        'tagline': 'Yearly care',
        'billing_interval': 'monthly',
        'default_fee': '1180.00',
        'fee_inclusive': true,
        'scope_text': 'Visit',
      },
    ],
    'total': 1,
  });
  return server;
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tapAndSettle(tester, button(label));
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: button(label)),
  );
  await settle(tester);
}

void main() {
  testWidgets('list has error, empty and data states', (tester) async {
    final server = _server();
    server.routes['GET /api/quotes'] = (500, {'detail': 'boom'});
    await pumpApp(tester, server, AppRole.sales, '/quotes');
    expect(find.text('Server error. Please try again in a moment.'), findsOne);

    server.ok('GET /api/quotes', {'items': [], 'total': 0});
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.text('No quotes yet'), findsOne);

    server.ok('GET /api/quotes', fixture('quotes'));
    await tester.fling(find.text('No quotes yet'), const Offset(0, 400), 1000);
    await settle(tester);
  });

  testWidgets("detail shows the server's figures", (tester) async {
    tallScreen(tester);
    final server = _server(
      changes: {
        'subtotal': '1000.00',
        'tax': '180.00',
        'cgst': '90.00',
        'sgst': '90.00',
        'total': '1180.00',
        'tax_mode': 'intra',
        'billing_interval': 'one_time',
      },
    );
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    expect(find.text('CGST'), findsOne);
    expect(find.text('SGST'), findsOne);
    expect(find.text('IGST'), findsNothing);
    expect(find.text('₹1,180'), findsNWidgets(2));
    expect(find.text('₹90'), findsNWidgets(2));
  });

  testWidgets('accept needs a confirmation and posts once', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.ok('POST /api/quotes/1/accept', fixture('quote'));
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    await tapAndSettle(tester, button('Accept'));
    expect(server.writes, isEmpty);
    await tester.tap(button('Cancel'));
    await settle(tester);
    expect(server.writes, isEmpty);

    await _confirm(tester, 'Accept');
    expect(server.writes.single.uri.path, '/api/quotes/1/accept');
  });

  testWidgets('a refused accept shows the server message', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.routes['POST /api/quotes/1/accept'] = (
      400,
      {'detail': 'Only draft quotes can be accepted'},
    );
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    await _confirm(tester, 'Accept');
    expect(find.text('Only draft quotes can be accepted'), findsOne);
  });

  testWidgets('a pending discount is decided only by an approver', (
    tester,
  ) async {
    tallScreen(tester);
    final server = _server(changes: {'approval_status': 'pending'});
    for (final role in [AppRole.sales, AppRole.manager]) {
      await pumpApp(tester, server, role, '/quotes/1');
      expect(find.textContaining('Waiting for admin or MD'), findsOne);
      expect(find.text('Approve discount'), findsNothing);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Reject'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }

    server.ok('POST /api/quotes/1/approve', fixture('quote'));
    server.ok('POST /api/quotes/1/reject', fixture('quote'));
    await pumpApp(tester, server, AppRole.md, '/quotes/1');
    await _confirm(tester, 'Approve discount');
    await _confirm(tester, 'Reject discount');
    expect(server.writes.map((r) => r.uri.path), [
      '/api/quotes/1/approve',
      '/api/quotes/1/reject',
    ]);
  });

  testWidgets('a rejected discount leaves only rejecting the quote', (
    tester,
  ) async {
    tallScreen(tester);
    final server = _server(changes: {'approval_status': 'rejected'});
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    expect(find.text('Accept'), findsNothing);
    expect(button('Reject'), findsOne);
  });

  testWidgets('an accepted order can be invoiced', (tester) async {
    tallScreen(tester);
    final server = _server(
      changes: {'status': 'accepted', 'sales_order_id': 12},
    );
    server.ok('POST /api/sales-orders/12/invoice', {'id': 12});
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    await _confirm(tester, 'Create invoice');
    expect(server.writes.single.uri.path, '/api/sales-orders/12/invoice');
  });

  testWidgets('share downloads the PDF and hands it over', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.ok('GET /api/quotes/1/pdf', 'pdf');
    await pumpApp(tester, server, AppRole.sales, '/quotes/1');
    await tapAndSettle(tester, button('Share PDF'));
    expect(server.shared, ['QUO-FC55F3CD.pdf']);
  });

  testWidgets('a plan quotation sends what the web sends', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.routes['POST /api/quotes'] = (201, fixture('quote'));
    await pumpApp(
      tester,
      server,
      AppRole.sales,
      '/quotes/new?client_id=1&deal_id=1',
    );
    await tapAndSettle(tester, button('Create quotation'));
    expect(server.writes, isEmpty);
    expect(find.text('Check the highlighted fields.'), findsOne);

    await tester.tap(find.text('Custom / one-off'));
    await settle(tester);
    await tester.tap(find.text('Care plan · ₹1,180').last);
    await settle(tester);
    await tapAndSettle(tester, button('Create quotation'));
    expect(server.writes.single.json, {
      'client_id': 1,
      'deal_id': 1,
      'billing_interval': 'monthly',
      'project': 'Yearly care',
      'plan_id': 7,
      'plan_name': 'Care plan',
      'title': 'Care plan',
      'fee': '1180',
      'fee_inclusive': true,
      'scope_text': 'Visit',
    });
  });

  testWidgets('line items are sent without any total or tax', (tester) async {
    tallScreen(tester);
    final server = _server();
    server.routes['POST /api/quotes'] = (201, fixture('quote'));
    server.ok('GET /api/clients', {
      'items': [
        {'id': 4, 'name': 'Neel Motors'},
      ],
      'total': 1,
    });
    server.ok('GET /api/products', {
      'items': [
        {'id': 1, 'name': 'AC service visit', 'unit_price': '1499.00'},
      ],
      'total': 1,
    });
    await pumpApp(tester, server, AppRole.sales, '/quotes/new');
    await tapAndSettle(tester, find.text('Line items'));
    await tapAndSettle(tester, find.text('Client'));
    await tapAndSettle(tester, find.widgetWithText(ListTile, 'Neel Motors'));

    await tapAndSettle(tester, find.text('Catalog product'));
    await tapAndSettle(
      tester,
      find.widgetWithText(ListTile, 'AC service visit'),
    );
    await tester.enterText(field('Quantity'), '2');
    await tapAndSettle(tester, button('Add item'));
    await tester.enterText(field('Description').last, 'Installation');
    await tester.enterText(field('Unit price (₹, before tax)').last, '5000');
    await tapAndSettle(tester, button('Create quotation'));

    expect(server.writes.single.json, {
      'client_id': 4,
      'billing_interval': 'one_time',
      'fee_inclusive': false,
      'items': [
        {'description': 'AC service visit', 'quantity': 2, 'product_id': 1},
        {'description': 'Installation', 'quantity': 1, 'unit_price': '5000'},
      ],
    });
  });
}
