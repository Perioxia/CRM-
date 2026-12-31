import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';

import 'harness.dart';

const _adjust = '/api/inventory/2/adjust';

Future<void> _removeTwo(WidgetTester tester) async {
  await tapOn(tester, find.text('Remove stock'));
  await type(tester, 'Quantity', '2');
  await tapOn(tester, inDialog('Continue'));
}

void main() {
  testWidgets('loading, error with retry, empty and data', (tester) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..replies['GET /api/inventory'] = (_) => gate.future;
    await open(tester, server, AppRole.purchase, '/stock', settle: false);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete((500, {'detail': 'boom'}));
    await tester.pumpAndSettle();
    expect(
      find.text('Server error. Please try again in a moment.'),
      findsOneWidget,
    );

    server.on('GET /api/inventory', {'items': <Object>[], 'total': 0});
    await tapOn(tester, find.text('Retry'));
    expect(find.text('No stock items'), findsOneWidget);
  });

  testWidgets('shows the server low stock flag and price', (tester) async {
    await open(tester, CatalogServer(), AppRole.purchase, '/stock');
    expect(find.text('Copper pipe 3m'), findsOneWidget);
    expect(find.textContaining('₹1,450'), findsOneWidget);
    // The filter chip and the one low item.
    expect(find.text('Low stock'), findsNWidgets(2));
  });

  testWidgets('only the purchase team can change stock', (tester) async {
    for (final role in [AppRole.md, AppRole.sales, AppRole.manager]) {
      await open(tester, CatalogServer(), role, '/stock');
      expect(find.text('Copper pipe 3m'), findsOneWidget);
      expect(find.text('Add stock'), findsNothing, reason: '$role');
      expect(find.text('Add item'), findsNothing, reason: '$role');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an adjustment is confirmed, sent once and blocks the buttons', (
    tester,
  ) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..replies['POST $_adjust'] = (_) => gate.future;
    await open(tester, server, AppRole.purchase, '/stock');

    await _removeTwo(tester);
    expect(
      find.text('Remove 2 nos from Copper pipe 3m. In stock now: 3.'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Cancel'));
    expect(server.writes, isEmpty);

    await _removeTwo(tester);
    await tester.tap(inDialog('Remove stock'));
    await tester.pump(const Duration(seconds: 1));
    expect(enabled(tester, 'Remove stock'), isFalse);
    expect(enabled(tester, 'Add stock'), isFalse);
    gate.complete((200, {}));
    await tester.pumpAndSettle();

    expect(server.sent('POST', _adjust).single.json, {'quantity_change': -2});
    expect(find.text('Stock updated'), findsOneWidget);
    expect(server.sent('GET', '/api/inventory').length, 2);
    expect(enabled(tester, 'Remove stock'), isTrue);
  });

  testWidgets('a refused adjustment shows the server message, no resend', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('POST $_adjust', {
        'detail': 'Insufficient stock for this adjustment',
      }, 400);
    await open(tester, server, AppRole.purchase, '/stock');
    await _removeTwo(tester);
    await tapOn(tester, inDialog('Remove stock'));
    expect(find.text('Insufficient stock for this adjustment'), findsOneWidget);
    expect(server.writes.length, 1);
  });

  testWidgets('delete names the item and uses the POST alias', (tester) async {
    final server = CatalogServer()..on('POST /api/inventory/2/delete', {});
    await open(tester, server, AppRole.purchase, '/stock');
    await tapOn(tester, find.byTooltip('Delete'));
    expect(
      find.textContaining('Permanently delete Copper pipe 3m'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Delete'));
    expect(server.writes.single.path, '/api/inventory/2/delete');
  });

  testWidgets('a new item is posted as typed', (tester) async {
    final server = CatalogServer()..on('POST /api/inventory', {});
    await open(tester, server, AppRole.purchase, '/stock');
    await tapOn(tester, find.text('Add item'));
    await type(tester, 'Item Name', 'Valve');
    await type(tester, 'Unit price', '12.75');
    await type(tester, 'Quantity', '4');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Add item'));
    expect(server.writes.single.json, {
      'name': 'Valve',
      'sku': '',
      'category': '',
      'unit': 'pcs',
      'unit_price': 12.75,
      'quantity': 4,
      'reorder_level': 0,
    });
  });

  testWidgets('scrolling reaches the next page', (tester) async {
    final row = (fixture('inventory')['items'] as List).first as Map;
    final server = CatalogServer()
      ..replies['GET /api/inventory'] = (request) {
        final skip = int.parse(request.query['skip']!);
        return (
          200,
          {
            'items': [
              for (var i = skip; i < 45 && i < skip + 30; i++)
                {...row, 'id': i + 1, 'name': 'Item $i'},
            ],
            'total': 45,
          },
        );
      };
    await open(tester, server, AppRole.sales, '/stock');
    await tester.scrollUntilVisible(
      find.text('Item 44'),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    expect(server.requests.map((r) => r.query['skip']), ['0', '30']);
  });
}
