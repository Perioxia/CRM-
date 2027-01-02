import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/pipeline_routes.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';
import 'package:perioxia_crm/features/clients/presentation/client_detail_screen.dart';
import 'package:perioxia_crm/features/finance/presentation/ledger_values.dart';
import 'package:perioxia_crm/features/md/presentation/md_invoices_screen.dart';
import 'package:perioxia_crm/features/notifications/notification_link.dart';

import '../catalog/harness.dart' show fixture;
import 'support.dart';

Map<String, dynamic> _quote({bool shareActive = false}) => {
  'id': 1,
  'quote_number': 'QUO-1',
  'client_id': 4,
  'status': 'draft',
  'share_active': shareActive,
  'total': '100.00',
  'project': 'Website',
  'website': 'example.com',
  'items': <Object>[],
};

void main() {
  testWidgets('a quote share link is made, copied out and revoked', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/quotes/1', _quote())
      ..on('GET /api/clients/4', {'id': 4, 'name': 'Neel Motors'})
      ..on('POST /api/quotes/1/share', {'url': '/p/quote/abc'})
      ..on('DELETE /api/quotes/1/share', null, 204);
    final sharer = RecordingSharer();
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/quotes/1',
      sharer: sharer,
      extraRoutes: pipelineRoutes,
    );
    server.on('GET /api/quotes/1', _quote(shareActive: true));
    await tapOn(tester, find.text('Client share link'));
    expect(server.writes.single.method, 'POST');
    expect(find.textContaining('/p/quote/abc'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Share link'));
    expect(sharer.texts.single, endsWith('/p/quote/abc'));

    await tapOn(tester, find.text('Revoke link'));
    await tapOn(tester, inDialog('Revoke'));
    expect(server.writes.last.method, 'DELETE');
  });

  testWidgets('the quotations list shows the project and shares the PDF', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/quotes', {
        'items': [_quote()],
        'total': 1,
      });
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/quotes',
      extraRoutes: pipelineRoutes,
    );
    expect(find.text('Website · example.com'), findsOneWidget);
    server.on('GET /api/quotes/1/pdf', null);
    await tapOn(tester, find.text('PDF'));
    expect(server.sent('GET', '/api/quotes/1/pdf'), hasLength(1));
  });

  testWidgets('orders show the figures and can be one client only', (
    tester,
  ) async {
    final server = CatalogServer();
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/orders?clientId=4&clientName=Neel+Motors',
    );
    expect(find.text('Total value'), findsOneWidget);
    expect(find.text('₹15,919.38'), findsOneWidget);
    expect(
      server
          .sent('GET', '/api/invoices')
          .every((r) => r.query['client_id'] == '4'),
      isTrue,
    );
    await tapOn(tester, find.byTooltip('Show all clients'));
    expect(server.sent('GET', '/api/invoices').last.query['client_id'], isNull);
  });

  testWidgets('an order cannot take more stock than there is', (tester) async {
    final server = CatalogServer();
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/orders?clientId=4&clientName=Neel+Motors',
    );
    await tapOn(tester, find.text('Create Order'));
    // The client the list was opened for is chosen already.
    expect(find.text('Neel Motors'), findsOneWidget);
    await tapOn(tester, find.text('Choose stock item'));
    await tapOn(tester, find.widgetWithText(ListTile, 'Copper pipe 3m'));
    await type(tester, 'Qty', '4');
    expect(find.text('₹5,800.00'), findsOneWidget);
    expect(find.text('₹1,044.00'), findsOneWidget);
    expect(find.text('₹6,844.00'), findsOneWidget);

    await tapOn(tester, find.widgetWithText(FilledButton, 'Create Order'));
    expect(
      find.textContaining('Available: 3, requested total: 4.'),
      findsOneWidget,
    );
    expect(server.writes, isEmpty);
  });

  testWidgets('the MD list counts, searches and filters every invoice', (
    tester,
  ) async {
    Map<String, Object?> row(int id, String client, String status) => {
      'id': 'INV-$id',
      'db_id': id,
      'client': client,
      'sales_rep_name': 'QA Sales',
      'amount': '₹10.00',
      'status': status,
      'dueDate': null,
      'paymentStatus': 'Awaiting',
    };
    final server = CatalogServer()
      ..on('GET /api/md/invoices', {
        'invoices': [
          row(1, 'Neel Motors', 'Overdue'),
          row(2, 'Sahyadri Clinic', 'Paid'),
        ],
        'total': 2,
      });
    await pumpAt(
      tester,
      server,
      AppRole.md,
      '/md-list',
      extraRoutes: [
        GoRoute(path: '/md-list', builder: (_, _) => const MdInvoicesScreen()),
      ],
    );
    expect(find.text('Total Volume'), findsOneWidget);
    await type(tester, 'Search by client or number', 'sahya');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('INV-2'), findsOneWidget);
    expect(find.text('INV-1'), findsNothing);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Overdue'));
    expect(find.text('No matching records found'), findsOneWidget);
  });

  testWidgets('an invoice shows its payment steps and terms', (tester) async {
    await pumpAt(tester, CatalogServer(), AppRole.sales, '/invoices/1');
    expect(find.text('Payment Timeline'), findsOneWidget);
    expect(find.text('Invoice Created'), findsOneWidget);
    expect(find.text('Invoice Sent'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Net \d+$')), findsOneWidget);
  });

  testWidgets('a deep discount is flagged for review', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/purchase/sales/1', {
        ...fixture('purchase_sale') as Map<String, dynamic>,
        'deal': {
          'amount': 850.0,
          'subtotal': 1000.0,
          'tax': 0.0,
          'discount': 150.0,
          'items': [
            {'description': 'Visit', 'quantity': 2, 'total': 1000.0},
          ],
        },
      });
    await pumpAt(tester, server, AppRole.purchase, '/purchase-sales/1');
    expect(find.text('Discount (15%)'), findsOneWidget);
    expect(find.text('High Discount Applied'), findsOneWidget);
    expect(find.text('2 × ₹500'), findsOneWidget);
    expect(find.text('Awaiting review'), findsOneWidget);
  });

  testWidgets('monitoring alerts open their evidence', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/purchase/monitoring', sample('monitoring'));
    await pumpAt(tester, server, AppRole.purchase, '/purchase-monitoring');
    expect(find.text('Purchase Signal Summary'), findsOneWidget);
    expect(
      find.text('All invoices on track. Settlement rate: 9.1%'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('6 draft invoices need attention'));
    expect(find.text('Low severity'), findsOneWidget);
    expect(find.text('Evidence'), findsOneWidget);
  });

  testWidgets('a ledger is shared as CSV and says when it is read-only', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/ledgers/stock_register', {
        ...fixture('ledger') as Map<String, dynamic>,
        'can_edit': false,
      });
    final sharer = RecordingSharer();
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/finance-ledgers/stock_register',
      sharer: sharer,
    );
    expect(find.text('View only'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Export'));
    final (name, type, text) = sharer.shared.single;
    expect((name, type), ('stock_register.csv', 'text/csv'));
    expect(text, contains('"Date","Product"'));
  });

  test('CSV cells are quoted and formulas are defused', () {
    const columns = <LedgerColumn>[
      (key: 'a', label: 'A', type: null, format: null),
      (key: 'b', label: 'B', type: null, format: null),
    ];
    expect(
      ledgerCsv(columns, [
        {'a': '=HYPERLINK("x")', 'b': -5},
        {'a': 'say "hi", twice'},
      ]),
      '"A","B"\r\n'
      '"\'=HYPERLINK(""x"")","-5"\r\n'
      '"say ""hi"", twice",""',
    );
  });

  testWidgets('stock follows the server every thirty seconds', (tester) async {
    final server = CatalogServer();
    await pumpAt(tester, server, AppRole.purchase, '/stock');
    expect(find.text('2 items'), findsOneWidget);
    final before = server.sent('GET', '/api/inventory').length;
    server.on('GET /api/inventory', {'items': <Object>[], 'total': 0});
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(server.sent('GET', '/api/inventory').length, before + 1);
    expect(find.text('No stock items'), findsOneWidget);
  });

  testWidgets('products are also found by HSN', (tester) async {
    final server = CatalogServer();
    await pumpAt(tester, server, AppRole.purchase, '/products');
    final product = (fixture('products')['items'] as List).firstWhere(
      (p) => p['hsn'] != null,
    );
    await type(
      tester,
      'Search by name, SKU, HSN, or type',
      product['hsn'] as String,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text(product['name'] as String), findsOneWidget);
    expect(server.sent('GET', '/api/products').last.query['q'], isNull);
  });

  testWidgets('a ?search= link filters the purchase invoices', (tester) async {
    final link = appPathForWebLink(
      '/purchase/invoices?search=Neel%20Motors',
      AppRole.purchase,
    )!;
    expect(Uri.parse(link).queryParameters['search'], 'Neel Motors');
    await pumpAt(tester, CatalogServer(), AppRole.purchase, link);
    expect(find.text('Neel Motors'), findsWidgets);
    expect(find.text('Sahyadri Clinic'), findsNothing);
  });

  testWidgets('sales approvals are found by their SAL number', (tester) async {
    await pumpAt(tester, CatalogServer(), AppRole.purchase, '/purchase-sales');
    expect(find.textContaining('pending review'), findsOneWidget);
    final first = (fixture('purchase_sales')['sales'] as List).first;
    await type(tester, 'Search client or amount', 'SAL-${first['id']}');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('SAL-'), findsWidgets);
  });

  testWidgets('a client offers an order for itself and a quotation', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('GET /api/clients/1', {
        ...jsonDecode(
          File('test/sales/fixtures/client_detail.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      });
    await pumpAt(
      tester,
      server,
      AppRole.sales,
      '/client',
      extraRoutes: [
        GoRoute(
          path: '/client',
          builder: (_, _) => const ClientDetailScreen(clientId: 1),
        ),
      ],
    );
    expect(find.text('Quotation'), findsOneWidget);
    await tapOn(tester, find.text('Create Order'));
    final client =
        jsonDecode(
              File('test/sales/fixtures/client_detail.json').readAsStringSync(),
            )['name']
            as String;
    expect(find.text(client), findsOneWidget);
  });
}
