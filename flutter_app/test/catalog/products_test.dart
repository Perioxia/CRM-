import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'harness.dart';

void main() {
  testWidgets('list, filter, error and empty states', (tester) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.purchase, '/products');
    expect(find.text('Annual contract'), findsOneWidget);
    expect(find.textContaining('₹8,450.50 · GST 28%'), findsOneWidget);
    expect(server.requests.single.query['active_only'], 'false');

    server.on('GET /api/products', {'detail': 'x'}, 500);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Service'));
    expect(server.requests.last.query['kind'], 'service');
    expect(find.text('Retry'), findsOneWidget);

    server.on('GET /api/products', {'items': <Object>[], 'total': 0});
    await tapOn(tester, find.text('Retry'));
    expect(find.text('No catalog items'), findsOneWidget);
  });

  testWidgets('create posts the web payload', (tester) async {
    final server = CatalogServer()..on('POST /api/products', {}, 201);
    await open(tester, server, AppRole.purchase, '/products');
    await tapOn(tester, find.text('Add product'));
    await type(tester, 'Name', 'Valve');
    await type(tester, 'Price', '99.99');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes.single.json, {
      'name': 'Valve',
      'sku': null,
      'kind': 'goods',
      'unit': 'unit',
      'unit_price': 99.99,
      'tax_rate': 18,
      'hsn': null,
    });
  });

  testWidgets('sales can add only services and subscriptions', (tester) async {
    final server = CatalogServer()..on('POST /api/products', {}, 201);
    await open(tester, server, AppRole.sales, '/products');
    await tapOn(tester, find.text('Add product'));
    expect(find.widgetWithText(ChoiceChip, 'Goods'), findsNothing);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Subscription'));
    await type(tester, 'Name', 'Care plan');
    await type(tester, 'Price / period', '500');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes.single.json['kind'], 'subscription');
    expect(server.writes.single.json['billing_interval'], 'monthly');
    expect(server.writes.single.json['unit'], 'seat');
  });

  testWidgets('edit sends a PATCH that can clear fields', (tester) async {
    final server = CatalogServer()..on('PATCH /api/products/1', {});
    await open(tester, server, AppRole.md, '/products/1');
    await tapOn(tester, find.text('Edit'));
    await type(tester, 'SKU', '');
    await type(tester, 'Price', '1600');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes.single.json, {
      'name': 'AC service visit',
      'sku': '',
      'kind': 'service',
      'unit': 'nos',
      'unit_price': 1600,
      'tax_rate': 18,
      'hsn': '9987',
    });
  });

  testWidgets('deactivate and delete are confirmed by name', (tester) async {
    final server = CatalogServer()
      ..on('PATCH /api/products/1', {})
      ..on('DELETE /api/products/1', {
        'detail': 'Product is used on a quote or invoice',
      }, 400);
    await open(tester, server, AppRole.purchase, '/products/1');
    await tapOn(tester, find.text('Deactivate'));
    expect(find.textContaining('AC service visit will stay'), findsOneWidget);
    await tapOn(tester, inDialog('Deactivate'));
    expect(server.writes.single.json, {'is_active': false});

    await tapOn(tester, find.text('Delete'));
    await tapOn(tester, inDialog('Delete'));
    expect(server.writes.last.method, 'DELETE');
    expect(find.text('Product is used on a quote or invoice'), findsOneWidget);
  });

  testWidgets('sales cannot change goods', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/products/1', {...fixture('product'), 'kind': 'goods'});
    await open(tester, server, AppRole.sales, '/products/1');
    expect(find.text('AC service visit'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('a missing product shows the server message', (tester) async {
    await open(tester, CatalogServer(), AppRole.purchase, '/products/99');
    expect(find.text('Not found'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
