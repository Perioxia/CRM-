import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';

import 'harness.dart';

/// Every list the area reads: the request, the captured response, the path to
/// the list in it and how many rows the response has.
final _lists =
    <(String, String, List<Object>, Future<int> Function(ProviderContainer))>[
      (
        '/api/products',
        'products',
        ['items'],
        (c) async =>
            (await c
                    .read(catalogRepositoryProvider)
                    .products(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/inventory',
        'inventory',
        ['items'],
        (c) async =>
            (await c.read(catalogRepositoryProvider).stock(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/clients',
        'clients',
        ['items'],
        (c) async =>
            (await c
                    .read(catalogRepositoryProvider)
                    .clients(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/price-books',
        'price_books',
        ['items'],
        (c) async =>
            (await c.read(catalogRepositoryProvider).priceBooks()).length,
      ),
      (
        '/api/price-books/1',
        'price_book',
        ['entries'],
        (c) async =>
            (await c.read(catalogRepositoryProvider).bookPrices(1)).length,
      ),
      (
        '/api/invoices',
        'invoices',
        ['items'],
        (c) async =>
            (await c
                    .read(invoiceRepositoryProvider)
                    .invoices(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/manager/invoices',
        'manager_invoices',
        ['items'],
        (c) async =>
            (await c
                    .read(invoiceRepositoryProvider)
                    .teamInvoices(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/invoices/1',
        'invoice',
        ['items'],
        (c) async =>
            (await c.read(invoiceRepositoryProvider).invoice(1)).lines.length,
      ),
      (
        '/api/purchase/dashboard',
        'purchase_dashboard',
        ['kpis'],
        (c) async =>
            (await c.read(purchaseRepositoryProvider).dashboard()).kpis.length,
      ),
      (
        '/api/purchase/dashboard',
        'purchase_dashboard',
        ['approval_queue'],
        (c) async =>
            (await c.read(purchaseRepositoryProvider).dashboard()).queue.length,
      ),
      (
        '/api/purchase/sales',
        'purchase_sales',
        ['sales'],
        (c) async =>
            (await c.read(purchaseRepositoryProvider).sales(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/purchase/sales/1',
        'purchase_sale',
        ['deal', 'items'],
        (c) async =>
            (await c.read(purchaseRepositoryProvider).sale(1)).lines.length,
      ),
      (
        '/api/purchase/invoices',
        'purchase_invoices',
        ['invoices'],
        (c) async =>
            (await c
                    .read(purchaseRepositoryProvider)
                    .invoices(skip: 0, limit: 30))
                .items
                .length,
      ),
      (
        '/api/purchase/invoices/1',
        'purchase_invoice',
        ['items'],
        (c) async =>
            (await c.read(purchaseRepositoryProvider).invoice(1)).lines.length,
      ),
      (
        '/api/purchase/monitoring',
        'purchase_monitoring',
        ['alerts'],
        (c) async => (await c.read(purchaseRepositoryProvider).monitoring())
            .alerts
            .length,
      ),
      (
        '/api/purchase/monitoring',
        'purchase_monitoring',
        ['risk_trend'],
        (c) async => (await c.read(purchaseRepositoryProvider).monitoring())
            .riskTrend
            .length,
      ),
      (
        '/api/ledgers/stock_register',
        'ledger',
        ['columns'],
        (c) async =>
            (await c.read(ledgerRepositoryProvider).ledger('stock_register'))
                .columns
                .length,
      ),
      (
        '/api/ledgers/stock_register',
        'ledger',
        ['rows'],
        (c) async =>
            (await c.read(ledgerRepositoryProvider).ledger('stock_register'))
                .rows
                .length,
      ),
    ];

ProviderContainer _container(CatalogServer server) => ProviderContainer.test(
  overrides: [httpAdapterProvider.overrideWithValue(server)],
  retry: (_, _) => null,
);

final _unexpected = throwsA(
  isA<ApiException>().having(
    (e) => e.message,
    'message',
    'The server sent an unexpected response.',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final (path, name, keys, count) in _lists) {
    final list = keys.join('.');

    test('$path reads every row of $list from the real response', () async {
      dynamic rows = fixture(name);
      for (final key in keys) {
        rows = rows[key];
      }
      expect(rows, isNotEmpty);
      expect(await count(_container(CatalogServer())), rows.length);
    });

    test('$path fails when $list is missing or renamed', () async {
      final body = fixture(name) as Map<String, dynamic>;
      var parent = body;
      for (final key in keys.take(keys.length - 1)) {
        parent = parent[key] as Map<String, dynamic>;
      }
      parent['renamed'] = parent.remove(keys.last);
      final server = CatalogServer()..on('GET $path', body);
      await expectLater(count(_container(server)), _unexpected);
    });
  }

  test('the ledger index reads the bare list and refuses a wrapper', () async {
    final real = _container(CatalogServer());
    expect(
      (await real.read(ledgerRepositoryProvider).ledgers()).length,
      (fixture('ledgers') as List).length,
    );
    final wrapped = CatalogServer()
      ..on('GET /api/ledgers', {'ledgers': fixture('ledgers')});
    await expectLater(
      _container(wrapped).read(ledgerRepositoryProvider).ledgers(),
      _unexpected,
    );
  });

  test('a row key that was renamed fails instead of showing zero', () async {
    final body = fixture('invoices') as Map<String, dynamic>;
    final row = (body['items'] as List).first as Map<String, dynamic>;
    row['amount'] = row.remove('total');
    final server = CatalogServer()..on('GET /api/invoices', body);
    await expectLater(
      _container(server)
          .read(invoiceRepositoryProvider)
          .invoices(skip: 0, limit: 30),
      _unexpected,
    );
  });

  test('a renamed field inside a detail or ledger row fails', () async {
    Future<void> refuses(
      String path,
      Map<String, dynamic> body,
      Future<Object?> Function(ProviderContainer) load,
    ) => expectLater(
      load(_container(CatalogServer()..on('GET $path', body))),
      _unexpected,
    );

    final invoice = fixture('invoice') as Map<String, dynamic>;
    invoice['irn_number'] = invoice.remove('irn');
    await refuses(
      '/api/invoices/1',
      invoice,
      (c) => c.read(invoiceRepositoryProvider).invoice(1),
    );

    final purchase = fixture('purchase_invoice') as Map<String, dynamic>;
    final line = (purchase['items'] as List).first as Map<String, dynamic>;
    line['price'] = line.remove('unit_price');
    await refuses(
      '/api/purchase/invoices/1',
      purchase,
      (c) => c.read(purchaseRepositoryProvider).invoice(1),
    );

    final ledger = fixture('ledger') as Map<String, dynamic>;
    (ledger['rows'] as List).first.remove('id');
    await refuses(
      '/api/ledgers/stock_register',
      ledger,
      (c) => c.read(ledgerRepositoryProvider).ledger('stock_register'),
    );
  });
}
