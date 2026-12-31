import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/data/repositories/commerce_settings_repository.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

import 'support.dart';

/// The captured book holds product 8; the catalog shows only product 3, so 8
/// stands for an inactive product whose price must survive a save.
CatalogServer _books() => CatalogServer()
  ..on('GET /api/price-books', sample('price_books'))
  ..on('GET /api/price-books/2', sample('price_book'))
  ..on('GET /api/products', {
    'items': [
      {
        'id': 3,
        'name': 'Annual contract',
        'sku': null,
        'kind': 'service',
        'billing_interval': null,
        'unit': 'job',
        'unit_price': 125000.0,
        'tax_rate': 18.0,
        'hsn': null,
        'stock_item_id': null,
        'stock_quantity': null,
        'is_active': true,
      },
    ],
    'total': 1,
  });

void main() {
  test('captured settings responses parse', () {
    final book = PriceBookSummary.fromJson(
      (sample('price_books')['items'] as List).first as Map<String, dynamic>,
    );
    expect(book.entryCount, 1);
    expect(
      PriceBookDetail.fromJson(sample('price_book') as Map<String, dynamic>)
          .prices,
      {8: 899.5},
    );
    final plan = ManagedPlan.fromJson(
      (sample('quote_plans')['items'] as List).first as Map<String, dynamic>,
    );
    expect(plan.isActive, isTrue);
    expect(plan.plan.defaultFee, 1500);
  });

  testWidgets('price books: error, empty, then the first book is the default', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/price-books', {'detail': 'No access'}, 403)
      ..on('POST /api/price-books', {'id': 2}, 201);
    await pumpAt(tester, server, AppRole.admin, '/price-books');
    expect(find.text('No access'), findsOneWidget);
    server.on('GET /api/price-books', {'items': []});
    await tapOn(tester, find.text('Retry'));
    expect(find.text('No books yet.'), findsOneWidget);

    await tapOn(tester, find.text('Add book'));
    await type(tester, 'New book name', ' Dealer ');
    await tapOn(tester, inDialog('Add'));
    expect(server.writes.single.json, {'name': 'Dealer', 'is_default': true});
  });

  testWidgets('price books: set default and delete are confirmed', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/price-books', {
        'items': [
          {
            'id': 2,
            'name': 'Dealer',
            'is_default': false,
            'is_active': true,
            'entry_count': 3,
          },
        ],
      })
      ..on('PATCH /api/price-books/2', {'id': 2})
      ..on('DELETE /api/price-books/2', null, 204);
    await pumpAt(tester, server, AppRole.purchase, '/price-books');
    await tapOn(tester, find.text('Set default'));
    expect(server.writes, isEmpty);
    await tapOn(tester, inDialog('Set default'));
    expect(server.writes.single.json, {'is_default': true});

    await tapOn(tester, find.text('Delete'));
    expect(find.text('Dealer and its 3 prices are removed.'), findsOneWidget);
    await tapOn(tester, inDialog('Delete'));
    expect(server.writes.last.method, 'DELETE');
  });

  testWidgets('saving prices keeps those of products not listed', (
    tester,
  ) async {
    final server = _books()
      ..on('PUT /api/price-books/2/entries', sample('price_book'));
    await pumpAt(tester, server, AppRole.md, '/price-books/2');
    await type(tester, 'Book price', '120000');
    await tapOn(tester, find.text('Save prices'));
    await tapOn(tester, inDialog('Save prices'));
    expect(server.writes.single.json, {
      'entries': [
        {'product_id': 8, 'unit_price': 899.5},
        {'product_id': 3, 'unit_price': 120000},
      ],
    });
  });

  testWidgets('quote plans: the admin adds and deletes', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/quote-plans', sample('quote_plans'))
      ..on('POST /api/quote-plans', {'id': 3}, 201)
      ..on('DELETE /api/quote-plans/2', null, 204);
    await pumpAt(tester, server, AppRole.admin, '/quote-plans');
    expect(find.text('₹1,500 incl. GST · Monthly'), findsOneWidget);

    await tapOn(tester, find.text('Add plan'));
    await type(tester, 'Name', 'Care');
    await type(tester, 'Default fee (₹)', '1,500');
    await tapOn(tester, find.text('Save plan'));
    expect(server.writes.single.json, {
      'name': 'Care',
      'tagline': null,
      'billing_interval': 'monthly',
      'default_fee': '1500',
      'fee_inclusive': true,
      'scope_text': null,
      'is_active': true,
    });

    await tapOn(tester, find.text('Delete'));
    await tapOn(tester, inDialog('Delete'));
    expect(server.writes.last.method, 'DELETE');
    expect(server.writes.last.path, '/api/quote-plans/2');
  });

  testWidgets('quote plans are read-only for sales', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/quote-plans', sample('quote_plans'));
    await pumpAt(tester, server, AppRole.sales, '/quote-plans');
    expect(find.text('Parity commerce plan'), findsOneWidget);
    expect(find.text('Add plan'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('approval thresholds are shown, saved and cleared', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/settings/approvals', sample('approvals'))
      ..on('PUT /api/settings/approvals', sample('approvals'));
    await pumpAt(tester, server, AppRole.md, '/approval-settings');
    expect(find.text('500000'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    await tapOn(tester, find.text('Save thresholds'));
    await tapOn(tester, inDialog('Save thresholds'));
    expect(server.writes.single.json, {
      'deal_approval_amount_threshold': '500000',
      'discount_approval_percent_threshold': 15,
    });

    await type(tester, 'Deal amount threshold (₹)', '');
    await type(tester, 'Max discount off list (%)', '');
    await tapOn(tester, find.text('Save thresholds'));
    await tapOn(tester, inDialog('Save thresholds'));
    expect(server.writes.last.json, {
      'deal_approval_amount_threshold': null,
      'discount_approval_percent_threshold': null,
    });
  });

  test('the menu lists each page only for those who may use it', () {
    Iterable<String> paths(AppRole role) =>
        menuSections(role).expand((s) => s.items).map((i) => i.path);
    expect(
      paths(AppRole.admin),
      containsAll(['/price-books', '/quote-plans', '/approval-settings']),
    );
    expect(paths(AppRole.purchase), contains('/price-books'));
    expect(paths(AppRole.purchase), isNot(contains('/approval-settings')));
    expect(paths(AppRole.sales), contains('/quote-plans'));
    expect(paths(AppRole.sales), isNot(contains('/price-books')));
    expect(paths(AppRole.platformAdmin), isNot(contains('/quote-plans')));
  });

  for (final path in [
    '/price-books',
    '/price-books/2',
    '/quote-plans',
    '/approval-settings',
  ]) {
    testWidgets('$path fits a small phone in Hindi, dark', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final server = _books()
        ..on('GET /api/quote-plans', sample('quote_plans'))
        ..on('GET /api/settings/approvals', sample('approvals'));
      await pumpAt(
        tester,
        server,
        AppRole.admin,
        path,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
